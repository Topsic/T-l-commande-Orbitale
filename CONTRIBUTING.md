# Contribuer à Télécommande Orbitale

## Workflow Git (Git Flow)

| Branche | Rôle |
|---|---|
| `main` | Versions publiées uniquement, chaque fusion est taguée `vX.Y.Z` |
| `develop` | Intégration : toujours compilable, tests au vert |
| `feature/<sujet>` | Nouvelle fonctionnalité, part de `develop` |
| `fix/<sujet>` | Correction, part de `develop` |
| `docs/<sujet>`, `chore/<sujet>` | Documentation, outillage, configuration |
| `release/<version>` | Préparation d'une version, part de `develop`, fusionnée dans `main` puis `develop` |
| `hotfix/<version>` | Correction urgente, part de `main` |

1. `git checkout develop && git pull`
2. `git checkout -b feature/mon-sujet`
3. Commits petits et atomiques (voir ci-dessous)
4. `git push -u origin feature/mon-sujet` puis Pull Request vers `develop`
5. Fusion (sans squash) une fois la CI verte et la revue faite, puis suppression de la branche

## Messages de commit

Format [Conventional Commits](https://www.conventionalcommits.org/fr/) :

```
<type>(<portée optionnelle>): <description à l'impératif, en anglais>
```

Types : `feat`, `fix`, `docs`, `test`, `refactor`, `perf`, `build`, `ci`, `chore`.
Portées courantes : `core`, `desktop`, `mobile`, `protocol`, `android`, `ios`.

## Tests et qualité

Le code s'écrit test d'abord : un test qui échoue, le code minimal, le test qui passe.

```powershell
# PC
cargo fmt --all --check --manifest-path desktop/Cargo.toml
cargo clippy --all-targets --manifest-path desktop/Cargo.toml -- -D warnings
cargo test --manifest-path desktop/Cargo.toml

# Mobile
cd mobile; flutter analyze; flutter test
```

Toute modification du protocole passe par `docs/protocol.md` **et**
`protocol/fixtures/`, que les deux suites de tests vérifient.

## Pull Requests

- Une PR = un sujet. Remplissez le modèle (résumé, type, checklist).
- Liez l'issue concernée (`Closes #N`).
- Ajoutez des captures pour tout changement visible.
