#!/usr/bin/env node
// Writes templates/databrowser.html, the page CSS serves for HTML requests, from the
// databrowser.html of the Mashlib installed in node_modules, so the page always matches the bundle.
// Also writes templates/static/build.json (served at /.well-known/sc/build.json), which says what
// the running image was built from; the SolidOS workflow reads it to decide whether to redeploy.
//
// A Mashlib release from npm is loaded from jsDelivr (Brotli, cached at the edge) instead of
// sending the 3.8 MB bundle uncompressed from App Service. A Mashlib built from git (the SolidOS
// test environment) is not on any CDN, so its page keeps loading the bundle from the server root,
// where config/base.json serves node_modules/mashlib/dist/.
'use strict';
const fs = require('fs');
const path = require('path');

const app = path.resolve(__dirname, '..');
const mashlib = path.join(app, 'node_modules', 'mashlib');
const { version } = JSON.parse(fs.readFileSync(path.join(mashlib, 'package.json'), 'utf8'));
const fromGit = fs.existsSync(path.join(mashlib, 'dist', '.from-git'));
let page = fs.readFileSync(path.join(mashlib, 'dist', 'databrowser.html'), 'utf8');

if (!fromGit) {
  const cdn = `https://cdn.jsdelivr.net/npm/mashlib@${version}/dist`;
  const replacements = [
    ['src="/mashlib.min.js"', `src="${cdn}/mashlib.min.js" crossorigin="anonymous"`],
    ['href="/mash.css"', `href="${cdn}/mash.css"`],
  ];
  for (const [from, to] of replacements) {
    if (!page.includes(from)) {
      throw new Error(`Mashlib ${version}: databrowser.html no longer contains ${from}; update docker/databrowser-page.js`);
    }
    page = page.replace(from, to);
  }
}

fs.writeFileSync(path.join(app, 'templates', 'databrowser.html'), page);
const build = {
  gitops: process.env.GITOPS_SHA || 'unknown',
  mashlib: version,
  mashlibSource: fromGit ? 'git' : 'npm',
  mashlibRef: process.env.MASHLIB_REF || null,
};
fs.writeFileSync(path.join(app, 'templates', 'static', 'build.json'), JSON.stringify(build, null, 2) + '\n');
console.log(`templates/databrowser.html: Mashlib ${version} from ${fromGit ? 'git, served by this server' : 'npm, loaded from jsDelivr'}`);
