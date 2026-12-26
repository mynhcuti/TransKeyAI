import { describe, expect, it } from "vitest";
import {
  BearerTokenAuthenticator,
  DisabledAuthenticator,
  PublicAuthenticator,
} from "../../src/plugins/auth.js";

describe("Authentication boundary", () => {
  it("DisabledAuthenticator allows all requests explicitly in development mode", () => {
    const auth = new DisabledAuthenticator();
    expect(auth.authenticate({})).toEqual({ authenticated: true, mode: "disabled" });
  });

  it("PublicAuthenticator allows keyless requests explicitly in public rate-limited mode", () => {
    const auth = new PublicAuthenticator();
    expect(auth.authenticate({})).toEqual({ authenticated: true, mode: "public" });
  });

  it("BearerTokenAuthenticator rejects missing, malformed, and wrong credentials", () => {
    const secret = "test-secret-with-more-than-thirty-two-characters-1234";
    const auth = new BearerTokenAuthenticator(secret);

    expect(auth.authenticate({})).toMatchObject({
      authenticated: false,
      code: "AUTHENTICATION_REQUIRED",
    });

    expect(auth.authenticate({ authorization: "Basic dXNlcjpwYXNz" })).toMatchObject({
      authenticated: false,
      code: "INVALID_AUTHENTICATION",
    });

    expect(auth.authenticate({ authorization: "Bearer wrong-token" })).toMatchObject({
      authenticated: false,
      code: "INVALID_AUTHENTICATION",
    });

    expect(auth.authenticate({ authorization: `Bearer ${secret}` })).toEqual({
      authenticated: true,
      mode: "bearer",
    });

    expect(auth.authenticate({ authorization: `bearer ${secret}` })).toEqual({
      authenticated: true,
      mode: "bearer",
    });
  });
});
