# ============================================================================
# Dockerfile for Customer API
# 
# This Dockerfile creates a containerized FastAPI application that:
# - Runs on Python 3.11
# - Listens on port 8080
# - Runs as a non-root user for security
# ============================================================================

# Use Python 3.11 slim image as base (smaller image size)
FROM python:3.11-slim

# Set working directory inside container
WORKDIR /app

# Create a non-root user for security best practices
# This reduces the attack surface if the container is compromised
RUN useradd -m appuser

# Copy requirements file first for better Docker layer caching
# If requirements.txt doesn't change, Docker can reuse the pip install layer
COPY requirements.txt /app/requirements.txt

# Install Python dependencies
# --no-cache-dir reduces image size by not storing pip cache
RUN pip install --no-cache-dir -r requirements.txt

# Copy the rest of the application code
COPY . /app

# Set environment variables for the application
ENV HOST=0.0.0.0 PORT=8080

# Expose port 8080 so the container can receive traffic
EXPOSE 8080

# Switch to non-root user before running the application
USER appuser

# Start the FastAPI application using Uvicorn ASGI server
# --host 0.0.0.0 makes it accessible from outside the container
# --port 8080 matches the EXPOSE directive above
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8080"]