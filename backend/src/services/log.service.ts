import { prisma } from "../config/prisma";

interface LogErrorInput {
  source: string;
  level?: string;
  message: string;
  stack?: string;
  context?: unknown;
  userId?: string;
  bakeryId?: string;
}

/** Best-effort error logging — never lets a logging failure mask the original error. */
export async function logError(input: LogErrorInput): Promise<void> {
  try {
    await prisma.errorLog.create({
      data: {
        source: input.source,
        level: input.level ?? "error",
        message: input.message,
        stack: input.stack,
        context: input.context ? JSON.parse(JSON.stringify(input.context)) : undefined,
        userId: input.userId,
        bakeryId: input.bakeryId,
      },
    });
  } catch (loggingError) {
    // eslint-disable-next-line no-console
    console.error("Failed to write ErrorLog:", loggingError);
  }
}
