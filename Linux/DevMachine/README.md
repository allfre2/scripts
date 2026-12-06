
# Developer Machine Setup Automation


## Configure Github

1. Request access to the github organization.

2. Go to Settings -> Developer Settings -> Personal access tokens -> Classic Tokens

3. Fill out the form. Configure repository full access and GPG and SSH key access.

4. Copy token and paste into config.json file under Git.Token and configure other options like username, github user, source directory, etc.

### Machine Setup

Give execution permissions to the setup.sh script:

```bash
chmod +x ./setup..sh
```

### Setup Github Keys and download all repositories

Configure the [config.json](./config.json) json file with your preferences and
the github token just generated.

```bash
./setup.sh --git
```

### Setup dependecies/tools

```bash
./setup.sh --apps
```

(!) Note: tries to avoid using snap at all cost, my experience has been that
applications installed with snap take way too much resources to run and
hinder the development process.
