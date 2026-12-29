// Serves the browser preview at http://localhost:4173. Run it with: node preview/server.js
// The art page may also save pictures in assets/.
const http = require("http"), fs = require("fs"), path = require("path");
const root = path.join(__dirname, "..");
const folders = ["preview", "assets"].map(name => path.join(root, name) + path.sep);
// Settings, and the parts the preview shares with the contest server.
const singles = [path.join(root, "Support", "Name.xcconfig"), path.join(root, "Support", "Contest.xcconfig"), path.join(root, "server", "src", "rules.js"), path.join(root, "server", "src", "calendar.js")];
const types = {
  ".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".css": "text/css; charset=utf-8",
  ".png": "image/png", ".webp": "image/webp", ".json": "application/json", ".ttf": "font/ttf",
};

http.createServer((request, response) => {
  let name = decodeURIComponent(new URL(request.url, "http://localhost").pathname);
  if (name === "/") { response.writeHead(302, { Location: "/preview/index.html" }); return response.end(); }
  const file = path.join(root, name);
  if (!singles.includes(file) && !folders.some(folder => file.startsWith(folder))) { response.writeHead(404); return response.end(); }
  if (request.method === "PUT") return save(request, response, file);
  fs.readFile(file, (error, data) => {
    if (error) { response.writeHead(404); return response.end(); }
    response.writeHead(200, { "Content-Type": types[path.extname(file)] || "application/octet-stream", "Cache-Control": "no-store" });
    response.end(data);
  });
}).listen(4173, "127.0.0.1", () => console.log("Preview: http://localhost:4173"));

function save(request, response, file) {
  const isOurPage = request.headers.origin === "http://localhost:4173" && request.headers.host === "localhost:4173";
  if (!isOurPage || !file.startsWith(folders[1]) || ![".png", ".webp"].includes(path.extname(file))) { response.writeHead(403); return response.end(); }
  const parts = [];
  request.on("data", part => parts.push(part));
  request.on("end", () => fs.writeFile(file, Buffer.concat(parts), error => { response.writeHead(error ? 500 : 204); response.end(); }));
}
