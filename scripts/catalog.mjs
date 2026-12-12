import { readFile, readdir } from 'node:fs/promises';
import { join } from 'node:path';

const imageFile = /\.(avif|gif|jpe?g|png|svg|webp)$/i;
const alphabetically = (a, b) => a.name.localeCompare(b.name, 'en', { sensitivity: 'base' }) || a.name.localeCompare(b.name, 'en');

export async function catalog(directory) {
  const folders = (await readdir(directory, { withFileTypes: true }))
    .filter(entry => entry.isDirectory() && !entry.name.startsWith('.')).sort(alphabetically);
  const coffees = [];
  for (const folder of folders) {
    const path = join(directory, folder.name);
    const files = (await readdir(path, { withFileTypes: true })).filter(entry => entry.isFile());
    const images = files.filter(entry => !entry.name.startsWith('.') && imageFile.test(entry.name)).sort(alphabetically);
    if (!images.length) continue;
    const coffee = {
      title: folder.name,
      images: images.map(file => `coffees/${encodeURIComponent(folder.name)}/${encodeURIComponent(file.name)}`)
    };
    if (files.some(file => file.name === 'card.json')) {
      try {
        coffee.facts = JSON.parse((await readFile(join(path, 'card.json'), 'utf8')).replace(/^\uFEFF/, ''));
      } catch (error) {
        throw new Error(`Could not read ${join(path, 'card.json')}: ${error.message}`, { cause: error });
      }
    }
    coffees.push(coffee);
  }
  return coffees;
}
