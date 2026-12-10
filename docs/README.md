# Documentation

Everything is Markdown in this repository. Start with the row that matches what you want to do.

| If you want to | Read |
| --- | --- |
| Know what Arrivato is, build it and learn its limits | [README.md](../README.md) |
| Contribute a change | [CONTRIBUTING.md](../CONTRIBUTING.md) |
| Work on the code as a coding agent, or want the short version | [AGENTS.md](../AGENTS.md) |
| Know why the app works the way it does | [decisions/](decisions/README.md) |
| Know why a development tool was chosen | [engineering.md](engineering.md) |
| Know what the tests cover and how to run them | [testing.md](testing.md) |
| Make a release | [releasing.md](releasing.md) |
| Check or change how the GitHub repository is set up | [repository-settings.md](repository-settings.md) |
| See which features are planned, and why in that order | [feature-study.md](feature-study.md) |
| Know what the app does with your data | [PRIVACY.md](../PRIVACY.md) |
| Report a security problem | [SECURITY.md](../SECURITY.md) |

## Keeping it true

- A change that makes a page wrong updates that page in the same pull request.
- A decision that shapes the app gets a record in [decisions/](decisions/README.md).
- `mise run lint:docs` checks that links between these files, and to headings inside them, still lead somewhere. CI runs it on every pull request.
- `mise run lint:docs:web` also checks the links to other websites. It needs the network and can fail for reasons outside the repository, so it is run by hand.
