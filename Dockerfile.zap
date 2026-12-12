FROM ghcr.io/zaproxy/zaproxy:stable@sha256:9624669db72f54d86c4b46a7064518bd9bf79d8c61a4c31befa9923489f328af

RUN zap.sh -cmd -addoninstall pscanrulesBeta \
    && zap.sh -cmd -silent -addonlist | grep -i pscanrulesbeta
