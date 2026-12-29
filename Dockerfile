FROM ballerina/ballerina:2201.13.3
USER root

ARG H2DB_VER=2.5.252
ADD "https://search.maven.org/remotecontent?filepath=com/h2database/h2/${H2DB_VER}/h2-${H2DB_VER}.jar" "/opt/test-runner/bin/platform-libs/com/h2database/h2/${H2DB_VER}/h2-${H2DB_VER}.jar"

RUN apk add --no-cache jq coreutils perl
RUN bal pull ballerinax/java.jdbc:1.15.1

WORKDIR /opt/test-runner

# line-trace.jar makes the student's program report each line it runs (programs.executed_lines).
COPY line-trace /tmp/line-trace
RUN sh /tmp/line-trace/build.sh /opt/test-runner/line-trace.jar && rm -r /tmp/line-trace

# stdout-per-line.jar sends each print of the student's program with the line that printed it (programs.stdout_per_line).
COPY stdout-per-line /tmp/stdout-per-line
RUN sh /tmp/stdout-per-line/build.sh /opt/test-runner/stdout-per-line.jar && rm -r /tmp/stdout-per-line

COPY bin/run.sh bin/run.sh
COPY bin/build-program.sh bin/build-program.sh
COPY bin/run-program.sh bin/run-program.sh
COPY bin/program_errors.awk bin/program_errors.awk
COPY bin/test-report-to-exercism-result bin/test-report-to-exercism-result

RUN bal build bin/test-report-to-exercism-result

ENTRYPOINT ["/opt/test-runner/bin/run.sh"]
