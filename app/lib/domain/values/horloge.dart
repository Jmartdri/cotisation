/// Horloge injectable : le domaine ne lit jamais l'heure par lui-même, il la
/// reçoit de la couche composition. Les services la portent pour rester
/// testables au déterminisme près.
typedef Horloge = DateTime Function();
