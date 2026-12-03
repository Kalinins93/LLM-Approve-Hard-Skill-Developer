import { Router } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma.js';
import { authenticate } from '../middleware/auth.js';
import { forbidAdminLearningData, requireRole } from '../middleware/rbac.js';
import { completeInterviewSession } from '../services/evaluation.service.js';
import { evaluateAnswer } from '../services/llm.service.js';

const router = Router();
router.use(authenticate, requireRole('USER'), forbidAdminLearningData);

router.post('/start', async (req, res) => {
  const schema = z.object({ level: z.enum(['JUNIOR', 'MIDDLE', 'SENIOR']).default('JUNIOR') });
  const parsed = schema.safeParse(req.body);
  if (!parsed.success) return res.status(400).json({ error: parsed.error.flatten() });

  const session = await prisma.interviewSession.create({
    data: { userId: req.user!.id, level: parsed.data.level },
  });

  const questions = await prisma.questionTemplate.findMany({
    where: { active: true, difficulty: parsed.data.level },
    include: { topic: true },
    take: 5,
  });
  const codingTasks = await prisma.codingTask.findMany({
    where: { active: true, difficulty: parsed.data.level },
    include: { topic: true },
    take: 1,
  });

  res.status(201).json({ session, questions, codingTasks });
});

router.post('/:id/answer', async (req, res) => {
  const schema = z.object({ questionId: z.string(), answerText: z.string().min(1) });
  const parsed = schema.safeParse(req.body);
  if (!parsed.success) return res.status(400).json({ error: parsed.error.flatten() });

  const session = await prisma.interviewSession.findFirst({
    where: { id: req.params.id, userId: req.user!.id, status: 'IN_PROGRESS' },
  });
  if (!session) return res.status(404).json({ error: 'Session not found' });

  const question = await prisma.questionTemplate.findUnique({ where: { id: parsed.data.questionId } });
  if (!question) return res.status(404).json({ error: 'Question not found' });

  // Immediate feedback (optional) - store answer; final evaluation on complete.
  const answer = await prisma.sessionAnswer.create({
    data: {
      sessionId: session.id,
      userId: req.user!.id,
      questionId: question.id,
      answerText: parsed.data.answerText,
    },
  });

  // Lightweight immediate feedback for UX
  const quick = await evaluateAnswer({
    question: question.prompt,
    referenceAnswer: question.referenceAnswer,
    rubric: question.rubric,
    userAnswer: parsed.data.answerText,
  });

  await prisma.sessionAnswer.update({
    where: { id: answer.id },
    data: { score: quick.score, feedback: JSON.stringify(quick) },
  });

  res.status(201).json({ answer: { ...answer, score: quick.score }, feedback: quick });
});

router.post('/:id/code', async (req, res) => {
  const schema = z.object({ taskId: z.string(), code: z.string().min(1), language: z.string().default('java') });
  const parsed = schema.safeParse(req.body);
  if (!parsed.success) return res.status(400).json({ error: parsed.error.flatten() });

  const session = await prisma.interviewSession.findFirst({
    where: { id: req.params.id, userId: req.user!.id, status: 'IN_PROGRESS' },
  });
  if (!session) return res.status(404).json({ error: 'Session not found' });

  const task = await prisma.codingTask.findUnique({ where: { id: parsed.data.taskId } });
  if (!task) return res.status(404).json({ error: 'Task not found' });

  // MVP: editor + auto-check by tests/LLM (no sandbox execution).
  const evaluation = await evaluateAnswer({
    question: `Coding task: ${task.title}\n${task.description}\nTest cases: ${task.testCases}`,
    referenceAnswer: 'Evaluate correctness, edge cases, complexity, and Java style.',
    rubric: 'Check logic against test cases, handle edge cases, readability.',
    userAnswer: parsed.data.code,
  });

  const submission = await prisma.codeSubmission.create({
    data: {
      sessionId: session.id,
      userId: req.user!.id,
      taskId: task.id,
      code: parsed.data.code,
      language: parsed.data.language,
      score: evaluation.score,
      feedback: JSON.stringify(evaluation),
      result: JSON.stringify({ mode: 'llm-test-check', criteria: evaluation.criteria }),
    },
  });

  res.status(201).json({ submission, feedback: evaluation });
});

router.post('/:id/complete', async (req, res) => {
  try {
    const result = await completeInterviewSession(req.params.id, req.user!.id);
    res.json(result);
  } catch (e) {
    return res.status(404).json({ error: e instanceof Error ? e.message : 'Not found' });
  }
});

router.get('/:id/report', async (req, res) => {
  const session = await prisma.interviewSession.findFirst({
    where: { id: req.params.id, userId: req.user!.id }, // owner scoping
    include: {
      evaluation: true,
      problemAreas: { include: { reinforcement: true, topic: true } },
      answers: { include: { question: { include: { topic: true } } } },
      submissions: { include: { task: true } },
    },
  });
  if (!session) return res.status(404).json({ error: 'Session not found' });
  res.json(session);
});

router.get('/', async (req, res) => {
  const sessions = await prisma.interviewSession.findMany({
    where: { userId: req.user!.id },
    orderBy: { startedAt: 'desc' },
    select: { id: true, status: true, level: true, startedAt: true, completedAt: true, overallScore: true },
  });
  res.json(sessions);
});

export default router;
