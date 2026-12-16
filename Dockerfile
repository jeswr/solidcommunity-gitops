# CSS + Mashlib + this repo's config, nothing else.
#
# CSS is built from a git ref rather than npm because the fixes solidcommunity.net needs
# are on CSS main but not yet in a release (7.2.0 predates them). Once a release contains
# them, swap the builder stage for a plain npm dependency.
# Default: CSS main plus the fork fixes (#132, #135, #136, #138-#140), the build the preview runs.
# The read cache in config/base.json needs #135 (stream-lock fix); upstream main without it
# crashes at start-up with "callback is not a function".
ARG CSS_REPO=https://github.com/jeswr/CommunitySolidServer.git
ARG CSS_REF=ca52454c297e54ecbf4ab83ebdae6ef4335c8512
# Mashlib normally comes from npm, at the version in package.json (live: the latest release, kept
# current by Dependabot). The SolidOS test environment sets MASHLIB_REF to a commit of SolidOS's
# working branch, and that build replaces the npm bundle.
ARG MASHLIB_REPO=https://github.com/SolidOS/mashlib.git
ARG MASHLIB_REF=
# Commit of this repo, recorded in /.well-known/sc/build.json.
ARG GITOPS_SHA=

FROM node:22-bookworm-slim AS css
ARG CSS_REPO
ARG CSS_REF
RUN apt-get update && apt-get install -y --no-install-recommends git ca-certificates && rm -rf /var/lib/apt/lists/*
WORKDIR /src
RUN git init -q . && git remote add origin "$CSS_REPO" \
 && git fetch -q --depth 1 origin "$CSS_REF" && git checkout -q FETCH_HEAD
RUN npm ci --ignore-scripts && npm run build && mkdir /out && npm pack --ignore-scripts --pack-destination /out

# Only does work when MASHLIB_REF is set; otherwise /out/mashlib stays empty.
FROM node:22-bookworm-slim AS mashlib
ARG MASHLIB_REPO
ARG MASHLIB_REF
RUN mkdir -p /out/mashlib && if [ -n "$MASHLIB_REF" ]; then \
      apt-get update && apt-get install -y --no-install-recommends git ca-certificates && rm -rf /var/lib/apt/lists/*; \
    fi
WORKDIR /src
RUN if [ -n "$MASHLIB_REF" ]; then \
      git init -q . && git remote add origin "$MASHLIB_REPO" \
      && git fetch -q --depth 1 origin "$MASHLIB_REF" && git checkout -q FETCH_HEAD \
      && npm ci && npm run build \
      && cp -r dist package.json /out/mashlib/ && touch /out/mashlib/dist/.from-git; \
    fi

FROM node:22-bookworm-slim
ARG MASHLIB_REF
ARG GITOPS_SHA
WORKDIR /app
ENV NODE_ENV=production
COPY package.json package-lock.json ./
COPY --from=css /out/*.tgz /tmp/css.tgz
RUN npm ci --omit=dev --ignore-scripts \
 && npm install --omit=dev --ignore-scripts --no-save /tmp/css.tgz \
 && rm /tmp/css.tgz && npm cache clean --force
# A Mashlib built from git replaces the npm package's bundle (CSS only serves its dist/ folder).
COPY --from=mashlib /out/mashlib /tmp/mashlib
RUN if [ -d /tmp/mashlib/dist ]; then \
      rm -rf node_modules/mashlib/dist && cp -r /tmp/mashlib/dist /tmp/mashlib/package.json node_modules/mashlib/; \
    fi && rm -rf /tmp/mashlib
COPY config ./config
COPY templates ./templates
COPY docker/databrowser-page.js ./docker/databrowser-page.js
RUN node docker/databrowser-page.js
COPY docker/entrypoint.sh /usr/local/bin/entrypoint.sh
USER node
EXPOSE 3000
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
