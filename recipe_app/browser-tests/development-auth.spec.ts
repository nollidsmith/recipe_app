import { expect, test } from "@playwright/test";

const email = process.env.SUPABASE_DEVELOPMENT_TEST_EMAIL;
const password = process.env.SUPABASE_DEVELOPMENT_TEST_PASSWORD;

test.describe("Development authenticated browser smoke", () => {
  test.skip(!email || !password, "requires the disposable Development test account");

  test("signs in, reaches a protected route, and signs out", async ({ page }) => {
    const pageErrors: Error[] = [];
    const failedRequests: string[] = [];
    page.on("pageerror", (error) => pageErrors.push(error));
    page.on("requestfailed", (request) => failedRequests.push(`${request.method()} ${request.url()}`));

    await page.goto("/login");
    await page.getByLabel("Email address").fill(email!);
    await page.getByLabel("Password").fill(password!);
    await page.getByRole("button", { name: "Sign in" }).click();

    await expect(page).toHaveURL(/\/$/);
    await expect(page.getByRole("heading", { name: "Recipes" })).toBeVisible();
    await expect(page.getByText(`Signed in as ${email}`)).toBeVisible();

    await page.goto("/recipes/new");
    await expect(page).toHaveURL(/\/recipes\/new$/);
    await expect(page.getByRole("heading", { name: "Add a recipe" })).toBeVisible();

    await page.goto("/");
    await expect(page.getByRole("heading", { name: "Recipes" })).toBeVisible();
    await page.getByRole("button", { name: "Sign out" }).click();
    await expect(page).toHaveURL(/\/login$/);
    await expect(page.getByRole("heading", { name: "Welcome back" })).toBeVisible();

    expect(pageErrors, pageErrors.map((error) => error.message).join("\n")).toEqual([]);

    // Profile and recipe reads are optional data loads for this auth gate. A
    // Development project may not have seeded application data yet; auth,
    // protected-route access, and sign-out are the blocking checks here.
    const blockingFailedRequests = failedRequests.filter((request) => !request.includes("/rest/v1/"));
    expect(blockingFailedRequests, blockingFailedRequests.join("\n")).toEqual([]);
  });
});
