# Flux Bootstrap Command

This command is recorded here as a record for how flux was initially configured for these repos.  Care should be taken when re-running this command, as it defaults to 'latest', and the flux project can change from invocation to invocation causing incompatibilities and confusion.

    flux bootstrap git --url=ssh://git@github.com/<YOUR-ORG>/<YOUR-REPO>.git --branch=main --path=cluster/<CLUSTER-NAME> --components-extra=image-reflector-controller,image-automation-controller
