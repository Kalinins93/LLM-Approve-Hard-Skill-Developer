import { prisma } from '../lib/prisma.js';
import { evaluateAnswer } from './llm.service.js';

export async function completeInterviewSession(sessionId: string, userId: string) {
  const session = await prisma.interviewSession.findFirst({
    where: { id: sessionId, userId }, // owner scoping
    include: {
      answers: { include: { question: { include: { topic: true } } } },
      submissions: { include: { task: { include: { topic: true } } } },
    },
  });
  if (!session) throw new Error('Session not found');
  if (session.status === 'COMPLETED') return session;

  const evaluations = [];
  for (const ans of session.answers) {
    const ev = await evaluateAnswer({
      question: ans.question.prompt,
      referenceAnswer: ans.question.referenceAnswer,
      rubric: ans.question.rubric,
      userAnswer: ans.answerText,
    });
    evaluations.push({ ans, ev });
    await prisma.sessionAnswer.update({
      where: { id: ans.id },
      data: { score: ev.score, feedback: JSON.stringify(ev) },
    });
  }

  // Coding submissions: MVP uses LLM/test-text feedback already stored; include in score.
  const answerScores = evaluations.map((e) => e.ev.score);
  const codeScores = session.submissions.map((s) => s.score ?? 0);
  const allScores = [...answerScores, ...codeScores];
  const overallScore = allScores.length ? Math.round((allScores.reduce((a, b) => a + b, 0) / (allScores.length * 5)) * 100) : 0;

  const strengths = evaluations.flatMap((e) => e.ev.strengths).slice(0, 10);
  const gaps = evaluations.flatMap((e) => e.ev.gaps).slice(0, 10);

  const evaluation = await prisma.sessionEvaluation.upsert({
    where: { sessionId },
    create: {
      sessionId,
      userId,
      summary: `Overall score: ${overallScore}/100`,
      strengths: JSON.stringify(strengths),
      gaps: JSON.stringify(gaps),
    },
    update: {
      summary: `Overall score: ${overallScore}/100`,
      strengths: JSON.stringify(strengths),
      gaps: JSON.stringify(gaps),
    },
  });

  // Problem areas + reinforcement items
  await prisma.reinforcementItem.deleteMany({ where: { sessionId, userId } });
  await prisma.problemArea.deleteMany({ where: { sessionId, userId } });

  for (const { ans, ev } of evaluations) {
    for (const p of ev.problemAreas) {
      const problem = await prisma.problemArea.create({
        data: {
          sessionId,
          userId,
          topicId: ans.question.topicId,
          question: ans.question.prompt,
          severity: p.severity,
          reason: p.reason,
        },
      });

      await prisma.reinforcementItem.createMany({
        data: [
          {
            userId,
            sessionId,
            problemAreaId: problem.id,
            type: 'EXPLANATION',
            title: `Объяснение: ${p.topic}`,
            content: JSON.stringify({ explanation: ev.idealAnswer, gap: p.reason }),
          },
          {
            userId,
            sessionId,
            problemAreaId: problem.id,
            type: 'TEST',
            title: `Тест: ${p.topic}`,
            content: JSON.stringify({
              question: `Проверьте понимание темы: ${p.topic}`,
              expectedPoints: [p.reason],
              followUp: ev.followUp,
            }),
          },
        ],
      });

      // Update private knowledge stats
      await prisma.userKnowledgeStat.upsert({
        where: { userId_topicId: { userId, topicId: ans.question.topicId } },
        create: {
          userId,
          topicId: ans.question.topicId,
          level: Math.max(0, Math.min(100, ev.score * 20)),
          attempts: 1,
          correct: ev.score >= 4 ? 1 : 0,
        },
        update: {
          attempts: { increment: 1 },
          correct: ev.score >= 4 ? { increment: 1 } : undefined,
          level: Math.max(0, Math.min(100, ev.score * 20)),
        },
      });
    }
  }

  await prisma.interviewSession.update({
    where: { id: sessionId },
    data: { status: 'COMPLETED', completedAt: new Date(), overallScore },
  });

  return { sessionId, overallScore, evaluationId: evaluation.id };
}
