import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import { config } from './config.js';
import authRoutes from './routes/auth.js';
import adminRoutes from './routes/admin.js';
import interviewRoutes from './routes/interviews.js';
import statsRoutes from './routes/stats.js';
import reinforcementRoutes from './routes/reinforcement.js';
import { errorHandler } from './middleware/error.js';

export const app = express();

app.use(helmet());
app.use(cors({ origin: config.corsOrigin, credentials: true }));
app.use(express.json({ limit: '1mb' }));

app.get('/api/health', (_req, res) => res.json({ ok: true }));

app.use('/api/auth', authRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/interviews', interviewRoutes);
app.use('/api/stats', statsRoutes);
app.use('/api/reinforcement', reinforcementRoutes);

app.use(errorHandler);
