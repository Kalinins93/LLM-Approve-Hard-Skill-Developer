import bcrypt from 'bcryptjs';
import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();

async function main() {
  const adminPassword = await bcrypt.hash('admin12345', 10);
  const userPassword = await bcrypt.hash('user12345', 10);

  const admin = await prisma.user.upsert({
    where: { email: 'admin@example.com' },
    update: {},
    create: { email: 'admin@example.com', passwordHash: adminPassword, role: 'ADMIN' },
  });

  const user = await prisma.user.upsert({
    where: { email: 'user@example.com' },
    update: {},
    create: { email: 'user@example.com', passwordHash: userPassword, role: 'USER' },
  });

  const topics = await Promise.all([
    prisma.topic.upsert({ where: { name: 'Core Java' }, update: {}, create: { name: 'Core Java', description: 'OOP, types, exceptions, generics' } }),
    prisma.topic.upsert({ where: { name: 'Collections' }, update: {}, create: { name: 'Collections', description: 'List, Set, Map, HashMap internals' } }),
    prisma.topic.upsert({ where: { name: 'Concurrency' }, update: {}, create: { name: 'Concurrency', description: 'Threads, ExecutorService, synchronization, CompletableFuture' } }),
  ]);

  await prisma.questionTemplate.createMany({
    data: [
      {
        topicId: topics[0].id,
        difficulty: 'JUNIOR',
        prompt: 'Объясните принципы ООП в Java и приведите примеры.',
        referenceAnswer: 'Инкапсуляция, наследование, полиморфизм, абстракция. Примеры: private поля + getters/setters, extends, interface/override, abstract class.',
        rubric: 'Корректность определений, примеры, ясность.',
      },
      {
        topicId: topics[1].id,
        difficulty: 'JUNIOR',
        prompt: 'Чем отличается HashMap от TreeMap? Когда что выбирать?',
        referenceAnswer: 'HashMap: O(1) average, no ordering. TreeMap: O(log n), sorted by key / NavigableMap.',
        rubric: 'Сложность, порядок, null-ключи, сценарии использования.',
      },
      {
        topicId: topics[2].id,
        difficulty: 'MIDDLE',
        prompt: 'Что такое volatile в Java и какие гарантии оно даёт?',
        referenceAnswer: 'Visibility guarantee, happens-before; prevents certain reordering; does not guarantee atomicity of compound actions.',
        rubric: 'Visibility, happens-before, atomicity limits, примеры.',
      },
    ],
  });

  await prisma.codingTask.createMany({
    data: [
      {
        topicId: topics[1].id,
        difficulty: 'JUNIOR',
        title: 'First Non-Repeating Character',
        description: 'Напишите метод, который возвращает первый неповторяющийся символ в строке или \'_\', если такого нет.',
        starterCode: 'public class Solution {\n    public char firstNonRepeating(String s) {\n        // TODO\n        return \'_\';\n    }\n}\n',
        testCases: JSON.stringify([
          { input: 'leetcode', expected: 'l' },
          { input: 'aabb', expected: '_' },
        ]),
      },
    ],
  });

  console.log({ admin: admin.email, user: user.email });
}

main().finally(() => prisma.$disconnect());
