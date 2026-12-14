# Démo Pellicule · 3 min 30

Slides : https://claude.ai/artifact/2mu4fCQeQ3TBJ7c7aF6nK4
App : https://delightful-arithmetic-f07ec7.netlify.app

## Avant de passer (2 min)
- [ ] Ordinateur connecté en organisateur, soirée « Meetup AI First » ouverte (page admin).
- [ ] Le mur ouvert dans un second onglet, en plein écran : bouton « Allumer le mur ».
- [ ] Le QR code de la soirée prêt à être montré (page admin) ou imprimé.
- [ ] Un voisin prévenu : il scannera avec l'appareil photo de son téléphone, pas avec une app de scan.
- [ ] Mode cave testé une fois : mode avion, photo, « la photo partira toute seule », réseau réactivé, la photo arrive.

## Le déroulé

**0:00 · Ta soirée en une phrase** (slide 1)
> « Pellicule, c'est l'appareil photo jetable des mariages, mais les photos arrivent pendant la soirée, au même endroit. L'invité n'installe rien et ne crée aucun compte. »

**0:15 · Le parcours invité, en direct** (passer sur le mur)
- Montrer le QR code. Le voisin scanne, appuie sur « Prendre une photo », photographie la salle.
> « Trois gestes : je scanne, je photographie, je vois. La tante y arrive. »
- Sa photo apparaît sur le mur en moins de 5 secondes avec le bandeau « +1 nouvelle photo ».
- Plan B si le réseau flanche : montrer les photos déjà envoyées par la salle, puis le mode cave.

**1:15 · Où vit quoi** (slide 2)
> « L'app est une page HTML statique sur Netlify, publiée depuis GitHub. Les photos sont des fichiers dans le stockage Supabase, et la liste, c'est une table Postgres qui garde seulement le chemin. La clé publique vit dans la page, la clé secrète nulle part. »

**1:45 · Le palier atteint et ce qui a bloqué** (slide 3)
> « Les quatre paliers, plus le mode cave. Pour le palier 3, on a testé en se faisant passer pour un invité : il ne peut ni supprimer, ni lister le bucket, ni envoyer autre chose qu'une image. »
> « Ce qui a bloqué : la traduction de Chrome qui a fait planter Supabase, un droit oublié sur les tables, et un vrai bug : la photo supprimée quittait la liste mais restait dans le bucket. »

**2:45 · Notre méthode** (slide 4)
> « On a utilisé Claude Code. On lui a donné le brief entier ; il a écrit le schéma et l'app, puis il a tout testé contre notre vrai Supabase. C'est comme ça qu'on a trouvé les bugs avant la démo. Ce qu'on referait : brancher le MCP Supabase dès le départ, pour éviter les copier-coller dans l'éditeur SQL. »

**3:15 · Fin**
> « Rien à installer, aucun compte, toute la soirée au même endroit. »

## Questions probables du jury
- **Pourquoi pas React ?** Rien à compiler, en ligne en 10 secondes, plus léger en 4G. La logique sensible vit dans Supabase, pas dans le front.
- **Un inconnu peut-il voir les photos ?** Il lui faut le code de la soirée (12 caractères aléatoires). Sans lui, on ne peut ni lister les soirées ni lister le bucket.
- **Et si quelqu'un poste une photo déplacée ?** L'organisateur la retire depuis sa galerie, le fichier est supprimé du stockage.
- **Les limites ?** Offre gratuite : 1 Go au total. Chaque photo est réduite à environ 300 Ko, soit environ 3 000 photos.

## Message Discord
Pellicule 📷 l'appareil photo jetable de la soirée, en version numérique.
Les invités scannent, photographient, voient : aucun compte, rien à installer.
App : https://delightful-arithmetic-f07ec7.netlify.app
Où vit quoi : page HTML sur Netlify · photos dans Supabase Storage · liste dans Supabase Postgres (RLS + 3 fonctions pour les invités)
Palier 4 atteint + mode cave (envoi différé hors réseau)
Méthode : Claude Code, brief complet → schéma SQL + app → tests de bout en bout contre Supabase
