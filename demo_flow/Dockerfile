ARG ACCOUNT_ID
ARG REGION=us-east-1
ARG PREFECT_TAG=3.6.28-python3.12

FROM ${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com/prefect-aws/prefect:${PREFECT_TAG}

WORKDIR /opt/prefect/flows
COPY hello_flow.py /opt/prefect/flows/hello_flow.py
