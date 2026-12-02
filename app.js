// Builds ESP Web Tools manifests on the fly from versions.json.
// versions.json is generated at deploy time from the GitHub releases of this repository:
//   { "latest": "v1.3.4", "versions": [ { "tag", "name", "published", "base" } ] }

const select = document.getElementById('versionSelect');
const statusEl = document.getElementById('versionStatus');
const errorEl = document.getElementById('loadError');
const buttons = [...document.querySelectorAll('esp-web-install-button')];

let manifestUrls = [];

function manifestFor(button, version) {
  const variant = button.dataset.variant;
  const chip = button.dataset.chip;
  const bootOffset = Number(button.dataset.bootOffset);
  const base = version.base.replace(/\/$/, '');
  return {
    name: `MBusino ${variant}`,
    version: version.name,
    builds: [{
      chipFamily: chip,
      parts: [
        { path: `${base}/${variant}-bootloader.bin`, offset: bootOffset },
        { path: `${base}/${variant}-partitions.bin`, offset: 0x8000 },
        { path: `${base}/${variant}-boot_app0.bin`, offset: 0xe000 },
        { path: `${base}/${variant}-app.bin`, offset: 0x10000 },
      ],
    }],
  };
}

function applyVersion(version) {
  const urls = [];
  for (const button of buttons) {
    const url = URL.createObjectURL(new Blob(
      [JSON.stringify(manifestFor(button, version))],
      { type: 'application/json' },
    ));
    button.setAttribute('manifest', url);
    urls.push(url);
  }
  // Old manifests are no longer needed.
  for (const url of manifestUrls) URL.revokeObjectURL(url);
  manifestUrls = urls;
  statusEl.textContent = version.tag === select.dataset.latest ? '· latest' : '';
}

async function init() {
  try {
    const response = await fetch('versions.json', { cache: 'no-store' });
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    const data = await response.json();
    if (!Array.isArray(data.versions) || data.versions.length === 0) {
      throw new Error('no versions');
    }

    select.innerHTML = '';
    for (const version of data.versions) {
      const option = document.createElement('option');
      option.value = version.tag;
      option.textContent = version.name;
      option.dataset.latest = version.tag === data.latest ? 'true' : 'false';
      select.append(option);
    }
    select.dataset.latest = data.latest || data.versions[0].tag;
    select.value = select.dataset.latest;
    select.disabled = false;

    const current = () => data.versions.find((v) => v.tag === select.value) || data.versions[0];
    applyVersion(current());
    select.addEventListener('change', () => applyVersion(current()));
    document.body.dataset.loading = 'false';
  } catch (error) {
    console.error('Loading firmware versions failed:', error);
    errorEl.hidden = false;
    select.innerHTML = '<option>unavailable</option>';
    document.body.dataset.loading = 'true';
  }
}

init();
