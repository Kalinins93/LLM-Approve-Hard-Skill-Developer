import { Router } from 'express';
import { prisma } from '../lib/prisma.js';
import { authenticate } from '../middleware/auth.js';
import { forbidAdminLearningData, requireRole } from '../middleware/rbac.js';

const router = Router();
router.use(authenticate, requireRole('USER'), forbidAdminLearningData);

router.get('/', async (req, res) => {
  const items = await prisma.reinforcementItem.findMany({
    where: { userId: req.user!.id },
    include: { problemArea: { include: { topic: true } } },
    orderBy: [{ status: 'asc' }, { createdAt: 'desc' }],
  });
  res.json(items);
});

router.post('/:id/complete', async (req, res) => {
  const item = await prisma.reinforcementItem.findFirst({
    where: { id: req.params.id, userId: req.user!.id },
  });
  if (!item) return res.status(404).json({ error: 'Not found' });

  const updated = await prisma.reinforcementItem.update({
    where: { id: item.id },
    data: { status: 'COMPLETED', completedAt: new Date() },
  });
  res.json(updated);
});

export default router;
