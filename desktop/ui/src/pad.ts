/** Raison envoyée par le serveur quand la manette ne se branche pas. */
export type PadStatus = "no_driver" | "failed";

export interface PadBanner {
  title: string;
  detail: string;
}

export function padBanner(status: PadStatus): PadBanner {
  if (status === "no_driver") {
    return {
      title: "La manette a besoin du pilote ViGEmBus.",
      detail:
        "Installez-le une fois sur ce PC depuis github.com/nefarius/ViGEmBus/releases, " +
        "puis rouvrez l'écran manette sur le téléphone.",
    };
  }
  return {
    title: "La manette n'a pas pu être branchée.",
    detail: "Rouvrez l'écran manette sur le téléphone pour réessayer.",
  };
}
