FROM node:24-alpine

RUN npm install --global --omit=dev --ignore-scripts --no-audit --no-fund peer@1.0.2

USER node
EXPOSE 9000
ENTRYPOINT ["peerjs"]
CMD ["--host", "0.0.0.0", "--port", "9000", "--path", "/peerjs", "--proxied"]
