import express, { Express } from "express";
import cors from "cors";
import helmet from "helmet";
import morgan from "morgan";
import path from "path";
import { env } from "./config/env";
import { errorHandler } from "./middleware/error.middleware";

import { healthRouter } from "./routes/health.routes";
import { authRouter } from "./routes/auth.routes";
import { adminRouter } from "./routes/admin.routes";
import { ownerRouter } from "./routes/owner.routes";
import { bakeryRouter } from "./routes/bakery.routes";
import { customerRouter } from "./routes/customer.routes";
import { categoryRouter } from "./routes/category.routes";
import { productRouter } from "./routes/product.routes";
import { batchRouter } from "./routes/batch.routes";
import { notificationRouter } from "./routes/notification.routes";
import { saleRouter } from "./routes/sale.routes";
import { expenseRouter } from "./routes/expense.routes";
import { supportRouter } from "./routes/support.routes";
import { logRouter } from "./routes/log.routes";

export function createApp(): Express {
  const app = express();

  app.use(helmet());
  // With CORS_ORIGINS set, only those browser origins may call the API. The
  // callback form (rather than passing the array straight to `cors`) is what
  // lets requests with no Origin through -- the mobile app, curl and
  // server-to-server calls all omit it, and rejecting those would break the
  // Android client.
  app.use(
    cors({
      origin(origin, callback) {
        if (!origin || env.corsOrigins.length === 0 || env.corsOrigins.includes(origin)) {
          callback(null, true);
          return;
        }
        callback(new Error(`Origin ${origin} is not allowed by CORS`));
      },
    }),
  );
  app.use(morgan("dev"));
  app.use(express.json());
  app.use("/uploads", express.static(path.resolve(env.uploadsDir)));

  app.use("/health", healthRouter);
  app.use("/auth", authRouter);
  app.use("/admin", adminRouter);
  app.use("/owner", ownerRouter);
  app.use("/bakery", bakeryRouter);
  app.use("/customers", customerRouter);
  app.use("/categories", categoryRouter);
  app.use("/products", productRouter);
  app.use("/batches", batchRouter);
  app.use("/notifications", notificationRouter);
  app.use("/sales", saleRouter);
  app.use("/expenses", expenseRouter);
  app.use("/support", supportRouter);
  app.use("/logs", logRouter);

  app.use((_req, res) => {
    res.status(404).json({ error: "Not found" });
  });

  app.use(errorHandler);

  return app;
}
