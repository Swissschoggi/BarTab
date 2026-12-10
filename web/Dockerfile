# Static site for bartap.info, served by nginx on Coolify.
# In Coolify: Build Pack = Dockerfile, Base Directory = /web, Port = 80.
FROM nginx:alpine

RUN rm -f /etc/nginx/conf.d/default.conf
COPY nginx.conf /etc/nginx/conf.d/default.conf

COPY . /usr/share/nginx/html
RUN rm -rf /usr/share/nginx/html/nginx.conf \
           /usr/share/nginx/html/Dockerfile \
           /usr/share/nginx/html/.dockerignore

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s \
  CMD wget -qO- http://127.0.0.1/healthz || exit 1
