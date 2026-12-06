import { test, expect } from '@playwright/test';

const UI_URL = 'https://automationintesting.online';
const API_URL = 'https://restful-booker.herokuapp.com';

test.describe('AlgoHire QA Assessment - Automated Smoke & Contract Suite', () => {

  test('1. Storefront loads rooms and exposes booking flow', async ({ page }) => {
    await page.goto(UI_URL, { waitUntil: 'networkidle' });
    await expect(page.locator('h1')).toContainText('Welcome to Shady Meadows B&B');

    const bookButtons = page.getByRole('link', { name: /Book now/i });
    await expect(bookButtons.first()).toBeVisible();
  });

  test('2. Contact form enforces mandatory field validation on empty submit', async ({ page }) => {
    await page.goto(UI_URL, { waitUntil: 'networkidle' });

    const submitButton = page.getByRole('button', { name: 'Submit' });
    await submitButton.scrollIntoViewIfNeeded();
    await submitButton.click();

    await expect(page.getByText('Name may not be blank')).toBeVisible();
    await expect(page.getByText('Email may not be blank')).toBeVisible();
  });

  test('3. Restful Booker API creates and retrieves a booking contract', async ({ request }) => {
    const createRes = await request.post(`${API_URL}/booking`, {
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      data: {
        firstname: 'Prasad',
        lastname: 'QA',
        totalprice: 200,
        depositpaid: true,
        bookingdates: {
          checkin: '2026-12-22',
          checkout: '2026-12-24',
        },
        additionalneeds: 'Breakfast',
      },
    });

    expect(createRes.status()).toBe(200);
    const createdBody = await createRes.json();
    expect(createdBody.bookingid).toBeTruthy();
    expect(createdBody.booking.firstname).toBe('Prasad');

    const getRes = await request.get(`${API_URL}/booking/${createdBody.bookingid}`, {
      headers: { Accept: 'application/json' },
    });
    expect(getRes.status()).toBe(200);
  });

});