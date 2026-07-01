#!/usr/bin/env bash
#
# (c) Copyright 2026 Swiss Post Ltd.
#
echo "Installing haproxy controller"
kubectl apply -f $EVOTING_INFRASTRUCTURE_HOME/end-to-end/shared/haproxy/haproxy-ingress.yaml

kubectl create secret tls localhost-cert --cert="$EVOTING_INFRASTRUCTURE_HOME/end-to-end/shared/haproxy/localhost.crt" --key="$EVOTING_INFRASTRUCTURE_HOME/end-to-end/shared/haproxy/localhost.key" -n haproxy-controller
kubectl get configmap --namespace haproxy-controller haproxy-kubernetes-ingress -o yaml > /tmp/haproxy-kubernetes-ingress.yaml
printf "data:\n  ssl-certificate: \"localhost-cert\"\n" >> /tmp/haproxy-kubernetes-ingress.yaml
kubectl apply -f /tmp/haproxy-kubernetes-ingress.yaml
rm /tmp/haproxy-kubernetes-ingress.yaml

echo -e "\033[1;32m"
echo "Ports on which the haproxy ingress controller is listening :"
kubectl get svc --namespace=haproxy-controller -o=custom-columns=HTTP:.spec.ports[0].nodePort,HTTPS:.spec.ports[1].nodePort
echo -e "\033[45m"
# https://stackoverflow.com/questions/64758012/location-of-kubernetes-config-directory-with-docker-desktop-on-windows
echo "If you wan to change them:"
echo "1. docker run -it --privileged --pid=host debian nsenter -t 1 -m -u -n -i sh"
echo "2. vi /etc/kubernetes/manifests/kube-apiserver.yaml"
echo "3. add following configuration in the file : - --service-node-port-range=80-36000"
echo "4. kubectl edit service haproxy-kubernetes-ingress -n haproxy-controller"
echo "5. Adapt NodePort values in the file"
echo -e "\033[0m"

