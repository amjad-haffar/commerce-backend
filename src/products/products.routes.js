import { Router } from "express";
import { findProductById, listProducts } from "./products.repository.js";

const router = Router();
const MAX_PRODUCT_ID = 2_147_483_647; // The id column is a PostgreSQL integer.

router.get("/", async (req, res) => {
  const { category } = req.query;

  if (
    category !== undefined &&
    (typeof category !== "string" || !category.trim())
  ) {
    return res.status(400).json({ message: "Provide one category name" });
  }

  const products = await listProducts(category?.trim());
  return res.json(products);
});

router.get("/:id", async (req, res) => {
  const { id } = req.params;

  if (!/^[1-9]\d*$/.test(id) || Number(id) > MAX_PRODUCT_ID) {
    return res.status(400).json({ message: "Invalid product ID" });
  }

  const product = await findProductById(id);

  if (!product) {
    return res.status(404).json({ message: "Product not found" });
  }

  return res.json(product);
});

export default router;
