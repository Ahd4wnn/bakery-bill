import ExcelJS from "exceljs";
import PDFDocument from "pdfkit";
import {
  Document,
  Packer,
  Paragraph,
  Table,
  TableCell,
  TableRow,
  TextRun,
  WidthType,
  HeadingLevel,
  AlignmentType,
  ShadingType,
} from "docx";

export type ExportFormat = "csv" | "xlsx" | "pdf" | "docx";

export interface ExportColumn {
  header: string;
  key: string;
  /** Character width for xlsx columns; also used to weight PDF column widths. */
  width?: number;
}

export interface ExportMeta {
  title: string;
  generatedAt: Date;
  /** Human-readable filter descriptions, e.g. "Bakery: Stark Bakeries". */
  filters: string[];
  /** Totals/aggregates appended after the table, e.g. "Total revenue: ₹4,200". */
  summary?: { label: string; value: string }[];
}

const BRAND = "8A5A2F"; // matches the app's inversePrimary/copper accent
const STRIPE = "F5F0EA";

function csvEscape(value: string): string {
  return /[",\n]/.test(value) ? `"${value.replace(/"/g, '""')}"` : value;
}

export function buildCsv(columns: ExportColumn[], rows: Record<string, unknown>[], meta: ExportMeta): string {
  const lines: string[] = [];
  lines.push(csvEscape(meta.title));
  lines.push(`Generated,${csvEscape(meta.generatedAt.toLocaleString())}`);
  if (meta.filters.length) lines.push(`Filters,${csvEscape(meta.filters.join(" | "))}`);
  lines.push(`Total rows,${rows.length}`);
  lines.push("");
  lines.push(columns.map((c) => csvEscape(c.header)).join(","));
  for (const row of rows) {
    lines.push(columns.map((c) => csvEscape(String(row[c.key] ?? ""))).join(","));
  }
  if (meta.summary?.length) {
    lines.push("");
    for (const s of meta.summary) lines.push(`${csvEscape(s.label)},${csvEscape(s.value)}`);
  }
  // Leading BOM so Excel (which guesses encoding, not always UTF-8) renders
  // non-ASCII characters like ₹ correctly instead of mangling them.
  return "﻿" + lines.join("\r\n");
}

export async function buildXlsx(
  columns: ExportColumn[],
  rows: Record<string, unknown>[],
  meta: ExportMeta,
): Promise<Buffer> {
  const workbook = new ExcelJS.Workbook();
  workbook.creator = "Bakery Billing System";
  workbook.created = meta.generatedAt;
  const sheet = workbook.addWorksheet(meta.title.slice(0, 31) || "Export");

  sheet.mergeCells(1, 1, 1, Math.max(columns.length, 1));
  const titleCell = sheet.getCell(1, 1);
  titleCell.value = meta.title;
  titleCell.font = { size: 16, bold: true, color: { argb: `FF${BRAND}` } };

  sheet.mergeCells(2, 1, 2, Math.max(columns.length, 1));
  const subtitleParts = [`Generated: ${meta.generatedAt.toLocaleString()}`];
  if (meta.filters.length) subtitleParts.push(`Filters: ${meta.filters.join(" | ")}`);
  subtitleParts.push(`Total rows: ${rows.length}`);
  sheet.getCell(2, 1).value = subtitleParts.join("   ·   ");
  sheet.getCell(2, 1).font = { italic: true, size: 10, color: { argb: "FF666666" } };

  sheet.addRow([]);

  const headerRow = sheet.addRow(columns.map((c) => c.header));
  headerRow.eachCell((cell) => {
    cell.font = { bold: true, color: { argb: "FFFFFFFF" } };
    cell.fill = { type: "pattern", pattern: "solid", fgColor: { argb: `FF${BRAND}` } };
    cell.alignment = { vertical: "middle" };
  });
  sheet.views = [{ state: "frozen", ySplit: 4 }];

  rows.forEach((row, i) => {
    const dataRow = sheet.addRow(columns.map((c) => row[c.key] ?? ""));
    if (i % 2 === 1) {
      dataRow.eachCell((cell) => {
        cell.fill = { type: "pattern", pattern: "solid", fgColor: { argb: `FF${STRIPE}` } };
      });
    }
  });

  columns.forEach((c, i) => {
    sheet.getColumn(i + 1).width = c.width ?? Math.max(12, c.header.length + 2);
  });

  if (meta.summary?.length) {
    sheet.addRow([]);
    for (const s of meta.summary) {
      const row = sheet.addRow([s.label, s.value]);
      row.getCell(1).font = { bold: true };
    }
  }

  const buffer = await workbook.xlsx.writeBuffer();
  return Buffer.from(buffer);
}

function docxHeaderCell(text: string): TableCell {
  return new TableCell({
    shading: { type: ShadingType.CLEAR, fill: BRAND },
    children: [new Paragraph({ children: [new TextRun({ text, bold: true, color: "FFFFFF" })] })],
  });
}

function docxCell(text: string, shaded: boolean): TableCell {
  return new TableCell({
    shading: shaded ? { type: ShadingType.CLEAR, fill: STRIPE } : undefined,
    children: [new Paragraph({ text })],
  });
}

export async function buildDocx(
  columns: ExportColumn[],
  rows: Record<string, unknown>[],
  meta: ExportMeta,
): Promise<Buffer> {
  const table = new Table({
    width: { size: 100, type: WidthType.PERCENTAGE },
    rows: [
      new TableRow({ children: columns.map((c) => docxHeaderCell(c.header)), tableHeader: true }),
      ...rows.map(
        (row, i) =>
          new TableRow({
            children: columns.map((c) => docxCell(String(row[c.key] ?? ""), i % 2 === 1)),
          }),
      ),
    ],
  });

  const subtitleParts = [`Generated: ${meta.generatedAt.toLocaleString()}`];
  if (meta.filters.length) subtitleParts.push(`Filters: ${meta.filters.join(" | ")}`);
  subtitleParts.push(`Total rows: ${rows.length}`);

  const doc = new Document({
    sections: [
      {
        children: [
          new Paragraph({ text: meta.title, heading: HeadingLevel.HEADING_1 }),
          new Paragraph({
            children: [new TextRun({ text: subtitleParts.join("   ·   "), italics: true, color: "666666" })],
            spacing: { after: 240 },
          }),
          table,
          ...(meta.summary?.length
            ? [
                new Paragraph({ text: "", spacing: { before: 240 } }),
                ...meta.summary.map(
                  (s) =>
                    new Paragraph({
                      alignment: AlignmentType.LEFT,
                      children: [new TextRun({ text: `${s.label}: `, bold: true }), new TextRun({ text: s.value })],
                    }),
                ),
              ]
            : []),
        ],
      },
    ],
  });

  return Packer.toBuffer(doc);
}

// PDFKit's standard 14 fonts use WinAnsiEncoding, which has no Rupee-sign
// glyph (added to Unicode in 2010, long after CP1252) -- it silently renders
// as a stray accent mark instead of throwing, so this must be caught by
// testing PDF output, not by type-checking. Embedding a Unicode font instead
// would need bundling a licensed TTF that's untested on the actual (Linux)
// deployment target; swapping to the "Rs." convention used across
// print/invoicing software is more portable for a base-14-font PDF.
function sanitizePdfText(text: string): string {
  // "₹1800" -> "Rs. 1800" (space reads better before a number), but
  // "(₹)" -> "(Rs.)" not "(Rs. )" -- only pad when a digit actually follows.
  return text.replace(/₹\s*(?=\d)/g, "Rs. ").replace(/₹\s*/g, "Rs.");
}

export function buildPdf(columns: ExportColumn[], rows: Record<string, unknown>[], meta: ExportMeta): Promise<Buffer> {
  return new Promise((resolve, reject) => {
    const doc = new PDFDocument({
      margin: 36,
      size: "A4",
      layout: columns.length > 5 ? "landscape" : "portrait",
    });
    const chunks: Buffer[] = [];
    doc.on("data", (chunk) => chunks.push(chunk));
    doc.on("end", () => resolve(Buffer.concat(chunks)));
    doc.on("error", reject);

    doc.fontSize(18).font("Helvetica-Bold").fillColor(`#${BRAND}`).text(sanitizePdfText(meta.title));
    doc.moveDown(0.2);
    doc.fontSize(9).font("Helvetica").fillColor("#666666");
    doc.text(`Generated: ${meta.generatedAt.toLocaleString()}`);
    if (meta.filters.length) doc.text(sanitizePdfText(`Filters: ${meta.filters.join(" | ")}`));
    doc.text(`Total rows: ${rows.length}`);
    doc.fillColor("#000000");
    doc.moveDown(1);

    const pageWidth = doc.page.width - doc.page.margins.left - doc.page.margins.right;
    const colWidth = pageWidth / Math.max(columns.length, 1);
    const rowHeight = 20;
    let y = doc.y;

    function drawHeader() {
      doc.rect(doc.page.margins.left, y, pageWidth, rowHeight).fill(`#${BRAND}`);
      doc.fillColor("#FFFFFF").font("Helvetica-Bold").fontSize(9);
      columns.forEach((c, i) => {
        doc.text(sanitizePdfText(c.header), doc.page.margins.left + i * colWidth + 4, y + 6, {
          width: colWidth - 8,
          ellipsis: true,
        });
      });
      doc.fillColor("#000000").font("Helvetica");
      y += rowHeight;
    }

    drawHeader();

    rows.forEach((row, idx) => {
      if (y + rowHeight > doc.page.height - doc.page.margins.bottom) {
        doc.addPage();
        y = doc.page.margins.top;
        drawHeader();
      }
      if (idx % 2 === 1) {
        doc.rect(doc.page.margins.left, y, pageWidth, rowHeight).fill(`#${STRIPE}`);
        doc.fillColor("#000000");
      }
      doc.fontSize(8).font("Helvetica");
      columns.forEach((c, i) => {
        doc.text(sanitizePdfText(String(row[c.key] ?? "")), doc.page.margins.left + i * colWidth + 4, y + 6, {
          width: colWidth - 8,
          ellipsis: true,
        });
      });
      y += rowHeight;
    });

    if (meta.summary?.length) {
      y += 10;
      doc.font("Helvetica-Bold").fontSize(10);
      for (const s of meta.summary) {
        if (y + rowHeight > doc.page.height - doc.page.margins.bottom) {
          doc.addPage();
          y = doc.page.margins.top;
        }
        doc.text(sanitizePdfText(`${s.label}: ${s.value}`), doc.page.margins.left, y);
        y += 16;
      }
    }

    doc.end();
  });
}

export function contentTypeFor(format: ExportFormat): string {
  switch (format) {
    case "csv":
      return "text/csv; charset=utf-8";
    case "xlsx":
      return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
    case "pdf":
      return "application/pdf";
    case "docx":
      return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
  }
}

export async function buildExport(
  format: ExportFormat,
  columns: ExportColumn[],
  rows: Record<string, unknown>[],
  meta: ExportMeta,
): Promise<Buffer | string> {
  switch (format) {
    case "csv":
      return buildCsv(columns, rows, meta);
    case "xlsx":
      return buildXlsx(columns, rows, meta);
    case "pdf":
      return buildPdf(columns, rows, meta);
    case "docx":
      return buildDocx(columns, rows, meta);
  }
}
