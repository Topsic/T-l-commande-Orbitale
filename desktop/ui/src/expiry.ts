// Expiration du code d'appairage : un seul renouvellement par code expiré.

export class ExpiryWatcher {
  private expiresAt = 0;
  private renewed = false;
  private readonly renew: () => void;

  constructor(renew: () => void) {
    this.renew = renew;
  }

  /** Nouveau code reçu : `expiresAt` en secondes Unix. */
  setExpiry(expiresAt: number): void {
    this.expiresAt = expiresAt;
    this.renewed = false;
  }

  secondsLeft(now: number): number {
    return Math.max(0, this.expiresAt - now);
  }

  /** Appelé chaque seconde ; demande un nouveau code une fois, à l'expiration. */
  tick(now: number): void {
    if (this.expiresAt === 0 || this.renewed || now < this.expiresAt) return;
    this.renewed = true;
    this.renew();
  }
}
