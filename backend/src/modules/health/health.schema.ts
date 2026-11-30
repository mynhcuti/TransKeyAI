export interface HealthResponse {
  status: "ok";
  service: "transkey-ai-backend";
  version: "v1";
  translation_available: boolean;
  provider_mode: "mock" | "unconfigured" | "configured";
  timestamp: string;
}

export function buildHealthResponse(options: {
  isAvailable: boolean;
  isMock: boolean;
}): HealthResponse {
  const providerMode: HealthResponse["provider_mode"] = !options.isAvailable
    ? "unconfigured"
    : options.isMock
      ? "mock"
      : "configured";

  return {
    status: "ok",
    service: "transkey-ai-backend",
    version: "v1",
    translation_available: options.isAvailable,
    provider_mode: providerMode,
    timestamp: new Date().toISOString(),
  };
}
