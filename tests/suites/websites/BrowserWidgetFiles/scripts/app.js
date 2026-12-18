import { configPath } from "./config.js";

const response = await fetch(configPath);
const config = await response.json();
document.getElementById("image").src = config.image;
