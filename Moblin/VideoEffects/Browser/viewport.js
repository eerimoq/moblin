function moblinScaleViewport(content, scale) {
  const properties = new Map();
  for (const property of content.toLowerCase().split(/[,;]/)) {
    const [name, value] = property.split("=").map((part) => part.trim());
    if (name) {
      properties.set(name, value);
    }
  }
  for (const name of ["width", "height"]) {
    if (properties.get(name) === `device-${name}`) {
      properties.delete(name);
      if (!properties.has("initial-scale")) {
        properties.set("initial-scale", "1");
      }
    }
  }
  for (const name of ["initial-scale", "minimum-scale", "maximum-scale"]) {
    const value = parseFloat(properties.get(name));
    if (!isNaN(value)) {
      properties.set(name, value / scale);
    }
  }
  return [...properties].map(([name, value]) => `${name}=${value}`).join(", ");
}

function moblinSetupViewport(scale) {
  const meta = document.createElement("meta");
  meta.name = "viewport";
  meta.content = "width=device-width, initial-scale=1";
  (document.head ?? document.documentElement).appendChild(meta);
  const scaledMetas = new WeakSet();
  const scaleMetas = () => {
    document.querySelectorAll('meta[name="viewport" i]').forEach((meta) => {
      if (!scaledMetas.has(meta)) {
        scaledMetas.add(meta);
        meta.content = moblinScaleViewport(meta.content, scale);
      }
    });
  };
  const observeHead = () => {
    if (document.head === null) {
      return false;
    }
    scaleMetas();
    new MutationObserver(scaleMetas).observe(document.head, { childList: true });
    return true;
  };
  scaleMetas();
  if (!observeHead()) {
    const observer = new MutationObserver(() => {
      if (observeHead()) {
        observer.disconnect();
      }
    });
    observer.observe(document, { childList: true, subtree: true });
  }
}
