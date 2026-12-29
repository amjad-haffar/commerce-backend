import app from "./src/app.js";

const port = Number(process.env.PORT ?? 3001);

app.listen(port, () => {
  console.log(`Commerce API listening on port ${port}`);
});
