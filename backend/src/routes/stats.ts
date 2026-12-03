import { Router } from 'express';
import { prisma } from '../lib/prisma.js';
import { authenticate } from '../middleware/auth.js';
import { forbidAdminLearningData, requireRole } from '../middleware/rbac.js';

const router = Router();
router.use(authenticate, requireRole('USER'), forbidAdminLearningData);

router.get('/', async (req, res) => {
  const userId = req.user!.id;
  const [stats, recentSessions, problemCount, reinforcementPending] = await Promise.all([
    prisma.userKnowledgeStat.findMany({
      where: { userId },
      include: { topic: true },
      orderBy: { updatedAt: 'desc' },
    }),
    prisma.interviewSession.findMany({
      where: { userId },
      orderBy: { startedAt: 'desc' },
      take: 10,
      select: { id: true, status: true, level: true, startedAt: true, overallScore: true },
    }),
    prisma.problemArea.count({ where: { userId } }),
    prisma.reinforcementItem.count({ where: { userId, status: 'PENDING' } }),
  ]);

  res.json({
    // Private to owner only. No admin endpoint exposes this data.
    stats,
    recentSessions,
    summary: {
      trackedTopics: stats.length,
      problemCount,
      reinforcementPending,
      averageScore: recentSessions.filter((s) => s.overallScore != null).length
        ? Math.round(
            recentSessions.filter((s) => s.overallScore != null).reduce((a, s) => a + (s.overallScore || 0), 0) /
              recentSessions.filter((s) => s.overallScore != null).length,
          )
        : null,
    },
  });
});

export default router;
