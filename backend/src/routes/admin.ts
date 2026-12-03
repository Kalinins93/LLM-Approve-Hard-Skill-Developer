import { Router } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma.js';
import { authenticate } from '../middleware/auth.js';
import { requireRole } from '../middleware/rbac.js';

const router = Router();
router.use(authenticate, requireRole('ADMIN'));

const topicSchema = z.object({ name: z.string().min(1), description: z.string().optional() });
const questionSchema = z.object({
  topicId: z.string(),
  difficulty: z.enum(['JUNIOR', 'MIDDLE', 'SENIOR']).default('JUNIOR'),
  prompt: z.string().min(1),
  referenceAnswer: z.string().optional(),
  rubric: z.string().optional(),
  active: z.boolean().optional(),
});
const codingTaskSchema = z.object({
  topicId: z.string(),
  difficulty: z.enum(['JUNIOR', 'MIDDLE', 'SENIOR']).default('JUNIOR'),
  title: z.string().min(1),
  description: z.string().min(1),
  starterCode: z.string().default('public class Solution {\n}\n'),
  testCases: z.string().default('[]'),
  active: z.boolean().optional(),
});

async function audit(adminId: string, action: string, targetType: string, targetId?: string) {
  // Metadata must not contain private user learning content.
  await prisma.adminAuditLog.create({ data: { adminId, action, targetType, targetId } });
}

// Topics
router.get('/topics', async (_req, res) => {
  res.json(await prisma.topic.findMany({ orderBy: { name: 'asc' } }));
});
router.post('/topics', async (req, res) => {
  const parsed = topicSchema.safeParse(req.body);
  if (!parsed.success) return res.status(400).json({ error: parsed.error.flatten() });
  const topic = await prisma.topic.create({ data: parsed.data });
  await audit(req.user!.id, 'CREATE', 'TOPIC', topic.id);
  res.status(201).json(topic);
});
router.put('/topics/:id', async (req, res) => {
  const parsed = topicSchema.partial().safeParse(req.body);
  if (!parsed.success) return res.status(400).json({ error: parsed.error.flatten() });
  const topic = await prisma.topic.update({ where: { id: req.params.id }, data: parsed.data });
  await audit(req.user!.id, 'UPDATE', 'TOPIC', topic.id);
  res.json(topic);
});
router.delete('/topics/:id', async (req, res) => {
  await prisma.topic.delete({ where: { id: req.params.id } });
  await audit(req.user!.id, 'DELETE', 'TOPIC', req.params.id);
  res.status(204).end();
});

// Questions
router.get('/questions', async (_req, res) => {
  res.json(await prisma.questionTemplate.findMany({ include: { topic: true }, orderBy: { createdAt: 'desc' } }));
});
router.post('/questions', async (req, res) => {
  const parsed = questionSchema.safeParse(req.body);
  if (!parsed.success) return res.status(400).json({ error: parsed.error.flatten() });
  const q = await prisma.questionTemplate.create({ data: parsed.data });
  await audit(req.user!.id, 'CREATE', 'QUESTION', q.id);
  res.status(201).json(q);
});
router.put('/questions/:id', async (req, res) => {
  const parsed = questionSchema.partial().safeParse(req.body);
  if (!parsed.success) return res.status(400).json({ error: parsed.error.flatten() });
  const q = await prisma.questionTemplate.update({ where: { id: req.params.id }, data: parsed.data });
  await audit(req.user!.id, 'UPDATE', 'QUESTION', q.id);
  res.json(q);
});

// Coding tasks
router.get('/coding-tasks', async (_req, res) => {
  res.json(await prisma.codingTask.findMany({ include: { topic: true }, orderBy: { createdAt: 'desc' } }));
});
router.post('/coding-tasks', async (req, res) => {
  const parsed = codingTaskSchema.safeParse(req.body);
  if (!parsed.success) return res.status(400).json({ error: parsed.error.flatten() });
  const task = await prisma.codingTask.create({ data: parsed.data });
  await audit(req.user!.id, 'CREATE', 'CODING_TASK', task.id);
  res.status(201).json(task);
});
router.put('/coding-tasks/:id', async (req, res) => {
  const parsed = codingTaskSchema.partial().safeParse(req.body);
  if (!parsed.success) return res.status(400).json({ error: parsed.error.flatten() });
  const task = await prisma.codingTask.update({ where: { id: req.params.id }, data: parsed.data });
  await audit(req.user!.id, 'UPDATE', 'CODING_TASK', task.id);
  res.json(task);
});

// User account management - metadata only, NO learning data.
router.get('/users', async (_req, res) => {
  const users = await prisma.user.findMany({
    select: { id: true, email: true, role: true, status: true, createdAt: true, updatedAt: true },
    orderBy: { createdAt: 'desc' },
  });
  res.json(users);
});
router.patch('/users/:id/status', async (req, res) => {
  const parsed = z.object({ status: z.enum(['ACTIVE', 'DISABLED']) }).safeParse(req.body);
  if (!parsed.success) return res.status(400).json({ error: parsed.error.flatten() });
  const user = await prisma.user.update({
    where: { id: req.params.id },
    data: { status: parsed.data.status },
    select: { id: true, email: true, role: true, status: true, createdAt: true },
  });
  await audit(req.user!.id, 'UPDATE_STATUS', 'USER', user.id);
  res.json(user);
});

export default router;
