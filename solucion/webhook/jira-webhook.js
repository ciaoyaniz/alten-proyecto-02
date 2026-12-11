try {
    var params = JSON.parse(value);

    if (!params.jira_url || !params.jira_user || !params.jira_token) {
        throw 'Faltan jira_url, jira_user o jira_token';
    }

    var request = new HttpRequest();
    request.addHeader('Content-Type: application/json');
    request.addHeader('Accept: application/json');
    request.addHeader('Authorization: Basic ' + btoa(params.jira_user + ':' + params.jira_token));

    var ticket = {
        fields: {
            project: {key: params.project},
            summary: params.summary,
            description: params.description,
            issuetype: {name: params.issue_type}
        }
    };

    var response = request.post(params.jira_url + '/rest/api/2/issue', JSON.stringify(ticket));
    var status = request.getStatus();

    if (status !== 201) {
        throw 'Jira respondió ' + status + ': ' + response;
    }

    var creado = JSON.parse(response);
    Zabbix.log(4, '[Jira lab] ticket creado: ' + creado.key);
    return 'OK ' + creado.key;
}
catch (error) {
    Zabbix.log(3, '[Jira lab] error: ' + error);
    throw 'Fallo al crear el ticket: ' + error;
}

// Opciones configuradas:
// ----------------------
// JSON.parse(value) -> Zabbix pasa los parámetros del media type en la variable value
// jira_token como parámetro -> el valor real viene de la macro secreta, no del script
// btoa(usuario:token) -> Jira Cloud pide Basic con el correo y el token de API
// /rest/api/2/issue -> la API v2 acepta la descripción como texto plano
// status !== 201 -> Jira devuelve 201 al crear, cualquier otro código es un fallo
// Zabbix.log(4 y 3) -> deja el éxito en nivel debug y el error en nivel warning
// throw en el catch -> el error sale en Reports > Action log
