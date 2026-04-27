from datetime import datetime

from prefect import flow, task


@task
def greet(name: str) -> str:
    return f"Hello, {name}, from Fargate at {datetime.utcnow().isoformat()}!"


@flow(name="hello-flow")
def hello_flow(name: str = "world") -> str:
    message = greet(name)
    print(message)
    return message


if __name__ == "__main__":
    hello_flow()
