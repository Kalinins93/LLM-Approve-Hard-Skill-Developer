import { config } from '../config.js';

export interface LlmEvaluation {
  score: number;
  criteria: { correctness: number; completeness: number; depth: number; clarity: number };
  strengths: string[];
  gaps: string[];
  problemAreas: Array<{ topic: string; severity: 'LOW' | 'MEDIUM' | 'HIGH'; reason: string }>;
  idealAnswer: string;
  followUp: string;
}

const fallback = (answer: string): LlmEvaluation => ({
  score: answer.trim().length > 50 ? 3 : 1,
  criteria: { correctness: 2, completeness: 2, depth: 1, clarity: 2 },
  strengths: answer.trim() ? ['Ответ получен'] : [],
  gaps: ['LLM не настроен или вернул невалидный ответ; требуется ручная/повторная проверка'],
  problemAreas: [{ topic: 'General Java', severity: 'MEDIUM', reason: 'Недостаточно данных для точной оценки' }],
  idealAnswer: 'Настройте LLM_API_KEY для получения эталонного ответа.',
  followUp: 'Можете привести пример из практики?',
});

export async function evaluateAnswer(input: {
  question: string;
  referenceAnswer?: string | null;
  rubric?: string | null;
  userAnswer: string;
}): Promise<LlmEvaluation> {
  if (!config.llm.apiKey) return fallback(input.userAnswer);

  const prompt = [
    'You are a senior Java interviewer. Evaluate the candidate answer.',
    'Return ONLY valid JSON with keys: score(0-5), criteria{correctness,completeness,depth,clarity}(0-5), strengths[], gaps[], problemAreas[{topic,severity(LOW|MEDIUM|HIGH),reason}], idealAnswer, followUp.',
    `Question: ${input.question}`,
    `Reference answer: ${input.referenceAnswer || 'N/A'}`,
    `Rubric: ${input.rubric || 'N/A'}`,
    `Candidate answer: ${input.userAnswer}`,
  ].join('\n\n');

  try {
    const resp = await fetch(`${config.llm.baseUrl}/chat/completions`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${config.llm.apiKey}`,
      },
      body: JSON.stringify({
        model: config.llm.model,
        temperature: 0.2,
        messages: [
          { role: 'system', content: 'Return strict JSON only.' },
          { role: 'user', content: prompt },
        ],
      }),
    });

    if (!resp.ok) return fallback(input.userAnswer);
    const data = (await resp.json()) as any;
    const content = data?.choices?.[0]?.message?.content;
    if (typeof content !== 'string') return fallback(input.userAnswer);
    const jsonStr = content.replace(/```json|```/g, '').trim();
    const parsed = JSON.parse(jsonStr);
    return {
      score: Number(parsed.score ?? 0),
      criteria: {
        correctness: Number(parsed.criteria?.correctness ?? 0),
        completeness: Number(parsed.criteria?.completeness ?? 0),
        depth: Number(parsed.criteria?.depth ?? 0),
        clarity: Number(parsed.criteria?.clarity ?? 0),
      },
      strengths: Array.isArray(parsed.strengths) ? parsed.strengths.map(String) : [],
      gaps: Array.isArray(parsed.gaps) ? parsed.gaps.map(String) : [],
      problemAreas: Array.isArray(parsed.problemAreas)
        ? parsed.problemAreas.map((p: any) => ({
            topic: String(p.topic || 'General'),
            severity: ['LOW', 'MEDIUM', 'HIGH'].includes(p.severity) ? p.severity : 'MEDIUM',
            reason: String(p.reason || ''),
          }))
        : [],
      idealAnswer: String(parsed.idealAnswer || ''),
      followUp: String(parsed.followUp || ''),
    };
  } catch {
    return fallback(input.userAnswer);
  }
}
