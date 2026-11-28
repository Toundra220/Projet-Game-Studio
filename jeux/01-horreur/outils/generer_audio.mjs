// Rôle    : génère les sons du jeu avec l'API ElevenLabs à partir de audio-prompts.json.
// Origine : ÉCRIT PAR CLAUDE
// Auteur  : Romain Lesur
// Date    : 2026-11-28
// Usage (depuis la racine du dépôt) :
//   node --env-file=.env jeux/01-horreur/outils/generer_audio.mjs [nom] [--ecraser] [--estimer]
// nom : ne génère que ce son (ex. cri_detection). La clé vient de ELEVENLABS_API_KEY.
import { readFile, writeFile, mkdir, access } from "node:fs/promises";

const dossier = new URL("./", import.meta.url);
const sortie = new URL("../assets/audio/", import.meta.url);
const args = process.argv.slice(2);
const ecraser = args.includes("--ecraser");
const estimer = args.includes("--estimer");
const filtre = args.find((a) => !a.startsWith("--"));

const cle = process.env.ELEVENLABS_API_KEY;
if (!cle) {
  console.error("ELEVENLABS_API_KEY absente : lancer avec node --env-file=.env ...");
  process.exit(1);
}

const { creature, sons } = JSON.parse(await readFile(new URL("audio-prompts.json", dossier), "utf8"));
await mkdir(sortie, { recursive: true });

async function existe(url) {
  try { await access(url); return true; } catch { return false; }
}

async function appeler(son, prompt) {
  const musique = son.type === "musique";
  const url = "https://api.elevenlabs.io/v1/" + (musique ? "music" : "sound-generation") + "?output_format=mp3_44100_128";
  const corps = musique
    ? { prompt, music_length_ms: Math.round(son.duree * 1000), force_instrumental: true }
    : { text: prompt, duration_seconds: son.duree, prompt_influence: 0.5, loop: !!son.boucle };
  return fetch(url, {
    method: "POST",
    headers: { "xi-api-key": cle, "Content-Type": "application/json" },
    body: JSON.stringify(corps),
  });
}

for (const son of sons) {
  if (filtre && son.nom !== filtre) continue;
  const prompt = son.prompt.replace("{creature}", creature);
  for (let i = 0; i < son.variantes; i++) {
    const fichier = son.nom + (son.variantes > 1 ? "_" + "ab"[i] : "") + ".mp3";
    const cible = new URL(fichier, sortie);
    if (!ecraser && (await existe(cible))) { console.log("déjà là :", fichier); continue; }
    if (estimer) { console.log("à générer :", fichier, son.duree + " s"); continue; }
    try {
      const rep = await appeler(son, prompt);
      if (rep.status !== 200) {
        console.error(`échec ${fichier} : HTTP ${rep.status} ${(await rep.text()).slice(0, 300)}`);
        continue;
      }
      const octets = Buffer.from(await rep.arrayBuffer());
      if (octets.length === 0) { console.error("échec", fichier, ": réponse vide"); continue; }
      await writeFile(cible, octets);
      console.log("ok :", fichier, (octets.length / 1024).toFixed(0) + " Ko");
    } catch (e) {
      console.error("échec", fichier, ":", e.message);
    }
  }
}
