# Pellicule

L'appareil photo jetable de la soirée, en version numérique.

## Où vit quoi
| Quoi | Où |
|---|---|
| L'application (`index.html`, `config.js`) | Hébergeur statique (Bailey, Netlify, Vercel…) |
| Les photos (fichiers) | Supabase Storage, bucket `photos` (images, 5 Mo max) |
| La liste des photos | Supabase Postgres, tables `events` et `photos` |

## Mise en route
1. Supabase > SQL Editor : coller et exécuter `supabase/setup.sql`.
2. Supabase > Authentication > Sign In / Providers > Email : désactiver « Confirm email ».
3. Remplir `config.js` avec l'adresse du projet et la clé **publique** (jamais la clé `service_role`).
4. Publier le dossier sur un hébergeur statique.

## Écrans
- `/` : l'organisateur crée son compte et sa soirée.
- `/?admin=CODE` : QR code, lien, galerie en direct, suppression, tout télécharger (zip).
- `/?e=CODE` : l'invité, sans compte. Il prend une photo et la voit apparaître.
- `/?wall=CODE` : le mur, pour le grand écran.

## Sécurité (palier 3)
- RLS activé partout. L'organisateur ne voit et ne supprime que ses soirées.
- Les invités n'ont aucun accès direct aux tables. Ils passent par `get_event`, `list_photos` et `add_photo`, qui exigent le code de la soirée.
- Le bucket accepte les envois uniquement dans le dossier d'une soirée qui existe. Seul l'organisateur peut supprimer.

## Bonus : le mode cave
Sans réseau, la photo est gardée sur le téléphone (IndexedDB). Elle part toute seule dès que ça capte.
