import { NextFunction, Request, Response } from 'express';
import type { Role } from '../types/roles.js';

export function requireRole(...roles: Role[]) {
  return (req: Request, res: Response, next: NextFunction) => {
    if (!req.user) return res.status(401).json({ error: 'Unauthorized' });
    if (!roles.includes(req.user.role)) {
      return res.status(403).json({ error: 'Forbidden' });
    }
    return next();
  };
}

// Critical privacy guard: admin must never access user-owned learning data.
export function forbidAdminLearningData(req: Request, res: Response, next: NextFunction) {
  if (req.user?.role === 'ADMIN') {
    return res.status(403).json({ error: 'Admin access to user learning data is forbidden' });
  }
  return next();
}
