import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import vm from 'node:vm';

// The Host web app's own copy of Meta's Embedded Signup call.
const page = readFileSync(new URL('../../apps/host/web/index.html', import.meta.url), 'utf8');
const signup = page.indexOf('catchStartWhatsappEmbeddedSignup');
assert.notEqual(signup, -1, 'the page defines the signup call');
const script = page.slice(
  page.lastIndexOf('<script>', signup) + '<script>'.length,
  page.indexOf('</script>', signup),
);

/** Runs the signup, with [messages] arriving from Meta before it closes. */
async function signUp(messages, { code = 'sample-code', origin = 'https://www.facebook.com' } = {}) {
  let listener = null;
  let options = null;
  const self = {
    addEventListener: (_, added) => { listener = added; },
    removeEventListener: () => { listener = null; },
    setTimeout: () => 1,
    clearTimeout: () => {},
    FB: {
      init: () => {},
      login: (done, given) => {
        options = given;
        for (const data of messages) listener?.({ origin, data: JSON.stringify(data) });
        done({ authResponse: code ? { code } : null });
      },
    },
  };
  vm.runInNewContext(script, { self, document: {} });
  const result = await self.catchStartWhatsappEmbeddedSignup({
    appId: 'app', configId: 'config', graphVersion: 'v23.0',
  });
  return { result: { ...result }, options };
}

const event = (name, data) => ({ type: 'WA_EMBEDDED_SIGNUP', event: name, data });

test('a new number comes back with its account and number', async () => {
  const { result, options } = await signUp([
    event('FINISH', { waba_id: '100', phone_number_id: '200', business_id: '300' }),
  ]);
  assert.deepEqual(result, {
    authorizationCode: 'sample-code', wabaId: '100', phoneNumberId: '200', businessId: '300',
  });
  assert.equal(options.extras.version, 'v5');
});

test('a number already in the WhatsApp Business app comes back without its number', async () => {
  const { result } = await signUp([
    event('FINISH_WHATSAPP_BUSINESS_APP_ONBOARDING', { waba_id: '100' }),
  ]);
  assert.deepEqual(result, {
    authorizationCode: 'sample-code', wabaId: '100', phoneNumberId: null, businessId: null,
  });
});

test('a cancelled or unfinished signup says so', async () => {
  await assert.rejects(signUp([event('CANCEL', {})]), /cancelled/u);
  await assert.rejects(signUp([event('FINISH', { waba_id: '100' })]), /identifiers/u);
  await assert.rejects(signUp([], { code: null }), /did not authorize/u);
});
