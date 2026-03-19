# Stage 1: Build Flutter
FROM debian:latest AS build

RUN apt-get update && apt-get install -y curl git unzip xz-utils libglu1-mesa

# Install Flutter
RUN git clone https://github.com/flutter/flutter.git /usr/local/flutter
ENV PATH="/usr/local/flutter/bin:/usr/local/flutter/bin/cache/dart-sdk/bin:${PATH}"

# Install specific version or pin if needed
RUN flutter doctor

# Copy project files
WORKDIR /app
COPY . .

# Fetch dependencies
RUN flutter pub get

# Build web - API_BASE_URL will be passed as a build-arg
ARG API_BASE_URL
RUN flutter build web --release --dart-define=API_BASE_URL=$API_BASE_URL

# Stage 2: Serve with Nginx
FROM nginx:alpine
COPY --from=build /app/build/web /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
