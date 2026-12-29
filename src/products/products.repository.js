import { pool } from "../db/pool.js";

const selectProducts = `
  SELECT id, name, description, old_price, current_price, category, image,
         stock_quantity
  FROM public.products
  WHERE is_active = true
`;

export async function listProducts(category) {
  const { rows } =
    category === undefined
      ? await pool.query(`${selectProducts} ORDER BY id`)
      : await pool.query(`${selectProducts} AND category = $1 ORDER BY id`, [
          category,
        ]);

  return rows;
}

export async function findProductById(id) {
  const { rows } = await pool.query(`${selectProducts} AND id = $1`, [id]);
  return rows[0] ?? null;
}
