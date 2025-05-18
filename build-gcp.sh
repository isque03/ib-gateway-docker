#docker build -f Dockerfile -t veloxly/pysystemtrade:latest .
docker-compose build
echo "Tagging and pushing to google cloud"
echo "If permission problems, execute: gcloud auth configure-docker us-east4-docker.pkg.dev"
#docker tag veloxly/pysystemtrade:latest us-east4-docker.pkg.dev/veloxly/pysystemtrade/pysystemtrade:latest
docker push us-east4-docker.pkg.dev/veloxly/pysystemtrade/ib-gateway:latest
