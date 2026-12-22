FROM python:3.12-slim
WORKDIR /fixture
COPY adapter.py test_adapter.py ./
USER 65534:65534
CMD ["python", "-B", "-m", "unittest", "-v", "test_adapter"]
