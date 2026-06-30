ARG IMAGE=intersystems/iris-community:latest-em
FROM $IMAGE

USER root
WORKDIR /home/irisowner/dev

COPY requirements.txt .

RUN python3 -m pip install -r requirements.txt --target /usr/irissys/mgr/python --upgrade

COPY iris.script ./
COPY module.xml ./
COPY src ./src

RUN mkdir -p /home/irisowner/dev/data /home/irisowner/dev/output \
    && chown -R ${ISC_PACKAGE_MGRUSER}:${ISC_PACKAGE_IRISGROUP} /home/irisowner/dev

USER ${ISC_PACKAGE_MGRUSER}

ENTRYPOINT ["/bin/bash", "-lc"]
CMD ["iris start IRIS && iris session IRIS < iris.script && iris stop IRIS quietly"]
