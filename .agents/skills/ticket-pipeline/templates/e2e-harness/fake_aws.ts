const S = "/private/tmp/claude-501/-Users-aziz-Documents-github-com-selfhost-dev-selfhost/942dc7ef-d896-4f0b-bbcc-4aa56dbfc204/scratchpad/orch7337/e2e";
const LOG = `${S}/fake_aws.log`;
const PORT = Number(process.env.FAKE_AWS_PORT || 31337);

const VPC_ID = "vpc-e2e7337";
const ACCOUNT = "123456789012";
const REGION = "us-east-1";

const SUBNETS = [
  { id: "subnet-e2e7337-a", az: "us-east-1a", public: true, cidr: "10.73.1.0/24" },
  { id: "subnet-e2e7337-b", az: "us-east-1b", public: false, cidr: "10.73.2.0/24" },
  { id: "subnet-e2e7337-c", az: "us-east-1c", public: true, cidr: "10.73.3.0/24" },
  { id: "subnet-e2e7337-d", az: "us-east-1d", public: true, cidr: "10.73.4.0/24" },
  { id: "subnet-e2e7337-e", az: "us-east-1e", public: true, cidr: "10.73.5.0/24" },
];
const subnetById = (id: string) => SUBNETS.find((s) => s.id === id);

type Mode = {
  run_instances_error: string | null;
  run_instances_message: string | null;
  fail_azs_by_type: Record<string, string[]>;
  run_instances_success_az: string | null;
  unoffered_azs: string[];
  unoffered_azs_by_type: Record<string, string[]>;
};
const defaultMode = (): Mode => ({
  run_instances_error: null,
  run_instances_message: null,
  fail_azs_by_type: { "t4g.large": ["us-east-1a", "us-east-1c"], "t4g.small": [] },
  run_instances_success_az: null,
  unoffered_azs: ["us-east-1d"],
  unoffered_azs_by_type: {},
});
let mode: Mode = defaultMode();

const launched: Record<string, { az: string; subnet: string; type: string; tags: Record<string, string>; name: string }> = {};
let seq = 0;

const log = (entry: Record<string, unknown>) => {
  const line = JSON.stringify({ ts: new Date().toISOString(), ...entry }) + "\n";
  require("fs").appendFileSync(LOG, line);
};

const xmlError = (code: string, message: string) =>
  `<?xml version="1.0" encoding="UTF-8"?>\n<Response><Errors><Error><Code>${code}</Code><Message>${message}</Message></Error></Errors><RequestID>e2e7337-req</RequestID></Response>`;

const xmlOk = (action: string, inner: string) =>
  `<?xml version="1.0" encoding="UTF-8"?>\n<${action}Response xmlns="http://ec2.amazonaws.com/doc/2016-11-15/"><requestId>e2e7337-req</requestId>${inner}</${action}Response>`;

const IAM_NS = "https://iam.amazonaws.com/doc/2010-05-08/";
const IAM_ROLE_ARN = `arn:aws:iam::${ACCOUNT}:role/AmazonSSMManagedInstanceCore`;
const IAM_PROFILE_ARN = `arn:aws:iam::${ACCOUNT}:instance-profile/AmazonSSMManagedInstanceCore-InstanceProfile`;
const xmlIam = (action: string, inner: string) =>
  `<?xml version="1.0" encoding="UTF-8"?>\n<${action}Response xmlns="${IAM_NS}"><${action}Result>${inner}</${action}Result><ResponseMetadata><RequestId>e2e7337-iam</RequestId></ResponseMetadata></${action}Response>`;
const xmlIamNoResult = (action: string) =>
  `<?xml version="1.0" encoding="UTF-8"?>\n<${action}Response xmlns="${IAM_NS}"><ResponseMetadata><RequestId>e2e7337-iam</RequestId></ResponseMetadata></${action}Response>`;

function iamResponse(action: string): { status: number; body: string } | null {
  switch (action) {
    case "GetRole":
    case "CreateRole":
      return { status: 200, body: xmlIam(action, `<Role><Path>/</Path><RoleName>AmazonSSMManagedInstanceCore</RoleName><RoleId>AROAe2e73370000</RoleId><Arn>${IAM_ROLE_ARN}</Arn><CreateDate>2026-01-01T00:00:00Z</CreateDate></Role>`) };
    case "ListRolePolicies":
      return { status: 200, body: xmlIam(action, `<PolicyNames/><IsTruncated>false</IsTruncated>`) };
    case "GetInstanceProfile":
      return { status: 200, body: xmlIam(action, `<InstanceProfile><Path>/</Path><InstanceProfileName>AmazonSSMManagedInstanceCore-InstanceProfile</InstanceProfileName><InstanceProfileId>AIPAe2e73370000</InstanceProfileId><Arn>${IAM_PROFILE_ARN}</Arn><CreateDate>2026-01-01T00:00:00Z</CreateDate><Roles><member><Path>/</Path><RoleName>AmazonSSMManagedInstanceCore</RoleName><RoleId>AROAe2e73370000</RoleId><Arn>${IAM_ROLE_ARN}</Arn><CreateDate>2026-01-01T00:00:00Z</CreateDate></member></Roles></InstanceProfile>`) };
    case "CreateInstanceProfile":
      return { status: 200, body: xmlIam(action, `<InstanceProfile><Path>/</Path><InstanceProfileName>AmazonSSMManagedInstanceCore-InstanceProfile</InstanceProfileName><InstanceProfileId>AIPAe2e73370000</InstanceProfileId><Arn>${IAM_PROFILE_ARN}</Arn><CreateDate>2026-01-01T00:00:00Z</CreateDate><Roles/></InstanceProfile>`) };
    case "PutRolePolicy":
    case "AttachRolePolicy":
    case "AddRoleToInstanceProfile":
    case "DeleteRolePolicy":
    case "DetachRolePolicy":
      return { status: 200, body: xmlIamNoResult(action) };
    default:
      return null;
  }
}

function jsonResponse(target: string): { status: number; body: string } | null {
  const op = target.split(".").pop();
  if (target.startsWith("ServiceQuotas")) {
    if (op === "GetServiceQuota") {
      return { status: 200, body: JSON.stringify({ Quota: { ServiceCode: "ec2", QuotaCode: "L-1216C47A", QuotaName: "Running On-Demand Standard instances", Value: 64.0, Unit: "None", Adjustable: true, GlobalQuota: false, UsageMetric: { MetricNamespace: "AWS/Usage", MetricName: "ResourceCount", MetricDimensions: { Class: "Standard", Resource: "On-Demand EC2 instances", Service: "EC2", Type: "Resource" }, MetricStatisticRecommendation: "Maximum" } } }) };
    }
    return { status: 200, body: "{}" };
  }
  if (target.startsWith("GraniteServiceVersion") || target.startsWith("CloudWatch")) {
    if (op === "GetMetricData") {
      return { status: 200, body: JSON.stringify({ MetricDataResults: [{ Id: "quota_usage", Timestamps: [new Date().toISOString()], Values: [0.0], StatusCode: "Complete", Label: "quota_usage" }], Messages: [] }) };
    }
    return { status: 200, body: "{}" };
  }
  return null;
}

function instanceXml(id: string, info: { az: string; subnet: string; type: string; name: string }) {
  return `<instanceId>${id}</instanceId><imageId>ami-e2e7337</imageId><instanceType>${info.type}</instanceType><instanceState><code>16</code><name>running</name></instanceState><privateDnsName>ip-10-73-1-10.ec2.internal</privateDnsName><dnsName>ec2-54-0-0-1.compute-1.amazonaws.com</dnsName><privateIpAddress>10.73.1.10</privateIpAddress><ipAddress>54.0.0.1</ipAddress><placement><availabilityZone>${info.az}</availabilityZone><groupName/><tenancy>default</tenancy></placement><subnetId>${info.subnet}</subnetId><vpcId>${VPC_ID}</vpcId><architecture>arm64</architecture><rootDeviceName>/dev/sda1</rootDeviceName><blockDeviceMappings><item><deviceName>/dev/sda1</deviceName><ebs><volumeId>vol-e2e7337-${id}</volumeId><status>attached</status><attachTime>2026-12-20T00:00:00Z</attachTime><deleteOnTermination>true</deleteOnTermination></ebs></item></blockDeviceMappings><launchTime>2026-12-20T00:00:00Z</launchTime><tagSet>${Object.entries(info.name ? { Name: info.name } : {}).map(([k, v]) => `<item><key>${k}</key><value>${v}</value></item>`).join("")}</tagSet>`;
}

function ec2Response(action: string, params: Record<string, string>): { status: number; body: string } {
  switch (action) {
    case "RunInstances": {
      const type = params["InstanceType"] || "unknown";
      let subnetId = params["NetworkInterface.1.SubnetId"] || "";
      if (!subnetId) {
        for (const k of Object.keys(params)) if (/^NetworkInterface\.\d+\.SubnetId$/.test(k)) subnetId = params[k];
      }
      const az = subnetById(subnetId)?.az || params["Placement.AvailabilityZone"] || "unknown";
      const tags: Record<string, string> = {};
      for (const k of Object.keys(params)) {
        const m = k.match(/^TagSpecification\.(\d+)\.Tag\.(\d+)\.Key$/);
        if (m) tags[params[k]] = params[`TagSpecification.${m[1]}.Tag.${m[2]}.Value`] || "";
      }
      const name = tags["Name"] || "";
      log({ kind: "run_instances_attempt", instance_type: type, subnet_id: subnetId, az, tags });
      if (mode.run_instances_error) {
        return { status: 400, body: xmlError(mode.run_instances_error, mode.run_instances_message || `E2E7337 fake ${mode.run_instances_error}`) };
      }
      const failAzs = mode.fail_azs_by_type[type] || [];
      if (failAzs.includes(az)) {
        return { status: 400, body: xmlError("InsufficientInstanceCapacity", `E2E7337 fake no capacity in ${az} for ${type}`) };
      }
      seq += 1;
      const id = `i-e2e7337${String(seq).padStart(4, "0")}`;
      const info = { az, subnet: subnetId, type, tags, name };
      launched[id] = info;
      log({ kind: "run_instances_success", instance_id: id, instance_type: type, subnet_id: subnetId, az, name });
      return { status: 200, body: xmlOk(action, `<reservationId>r-e2e7337</reservationId><ownerId>${ACCOUNT}</ownerId><instancesSet><item>${instanceXml(id, info)}</item></instancesSet>`) };
    }
    case "DescribeInstances": {
      const ids: string[] = [];
      for (const k of Object.keys(params)) if (/^InstanceId\.\d+$/.test(k)) ids.push(params[k]);
      if (ids.length === 0 && params["InstanceIds"]) ids.push(params["InstanceIds"]);
      const items = ids.filter((id) => launched[id]).map((id) => `<item>${instanceXml(id, launched[id])}</item>`).join("");
      return { status: 200, body: xmlOk(action, `<reservationSet><item><reservationId>r-e2e7337</reservationId><ownerId>${ACCOUNT}</ownerId><instancesSet>${items}</instancesSet></item></reservationSet>`) };
    }
    case "DescribeSubnets": {
      const ids: string[] = [];
      for (const k of Object.keys(params)) if (/^SubnetId\.\d+$/.test(k)) ids.push(params[k]);
      const filtered = ids.length > 0 ? SUBNETS.filter((s) => ids.includes(s.id)) : [...SUBNETS].reverse();
      const items = filtered
        .map((s) => `<item><subnetId>${s.id}</subnetId><state>available</state><vpcId>${VPC_ID}</vpcId><cidrBlock>${s.cidr}</cidrBlock><availableIpAddressCount>250</availableIpAddressCount><availabilityZone>${s.az}</availabilityZone><defaultForAz>false</defaultForAz><mapPublicIpOnLaunch>${s.public}</mapPublicIpOnLaunch><tagSet><item><key>Name</key><value>e2e7337-${s.az}</value></item></tagSet></item>`)
        .join("");
      return { status: 200, body: xmlOk(action, `<subnetSet>${items}</subnetSet>`) };
    }
    case "DescribeRouteTables": {
      let subnetId = "";
      for (const k of Object.keys(params)) {
        if (/^Filter\.\d+\.Name$/.test(k) && params[k] === "association.subnet-id") {
          subnetId = params[k.replace(/\.Name$/, ".Value.1")] || "";
        }
      }
      if (!subnetId) for (const k of Object.keys(params)) if (/^RouteTableId/.test(k)) subnetId = params[k];
      const s = subnetById(subnetId);
      const gateway = s && !s.public ? `<natGatewayId>nat-e2e7337</natGatewayId>` : `<gatewayId>igw-e2e7337</gatewayId>`;
      const item = `<routeTableId>rtb-e2e7337-${subnetId || "main"}</routeTableId><vpcId>${VPC_ID}</vpcId><routeSet><item><destinationCidrBlock>0.0.0.0/0</destinationCidrBlock>${gateway}<state>active</state><origin>CreateRoute</origin></item><item><destinationCidrBlock>${VPC_ID === "" ? "" : "10.73.0.0/16"}</destinationCidrBlock><gatewayId>local</gatewayId><state>active</state><origin>CreateRouteTable</origin></item></routeSet><associationSet><item><routeTableAssociationId>rtbassoc-e2e7337</routeTableAssociationId><routeTableId>rtb-e2e7337-${subnetId || "main"}</routeTableId><subnetId>${subnetId}</subnetId><main>false</main></item></associationSet>`;
      return { status: 200, body: xmlOk(action, `<routeTableSet><item>${item}</item></routeTableSet>`) };
    }
    case "DescribeVpcs": {
      return { status: 200, body: xmlOk(action, `<vpcSet><item><vpcId>${VPC_ID}</vpcId><state>available</state><cidrBlock>10.73.0.0/16</cidrBlock><dhcpOptionsId>dopt-e2e7337</dhcpOptionsId><instanceTenancy>default</instanceTenancy><tagSet><item><key>Name</key><value>e2e7337-vpc</value></item></tagSet></item></vpcSet>`) };
    }
    case "DescribeInstanceTypeOfferings": {
      const filters = Array.from({ length: 10 }, (_, i) => i + 1).map((i) => ({ name: params[`Filter.${i}.Name`], values: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10].map((j) => params[`Filter.${i}.Value.${j}`]).filter(Boolean) })).filter((f) => f.name);
      const type = filters.find((f) => f.name === "instance-type")?.values[0] || "t4g.large";
      const locations = filters.find((f) => f.name === "location")?.values || [];
      const locationType = params["LocationType"] || "region";
      if (locationType === "region") {
        return { status: 200, body: xmlOk(action, `<instanceTypeOfferingSet><item><instanceType>${type}</instanceType><location>${REGION}</location><locationType>region</locationType></item></instanceTypeOfferingSet>`) };
      }
      const unoffered = mode.unoffered_azs_by_type[type] || mode.unoffered_azs;
      const offered = locations.filter((l) => !unoffered.includes(l));
      const items = offered.map((l) => `<item><instanceType>${type}</instanceType><location>${l}</location><locationType>availability-zone</locationType></item>`).join("");
      return { status: 200, body: xmlOk(action, `<instanceTypeOfferingSet>${items}</instanceTypeOfferingSet>`) };
    }
    case "DescribeInstanceTypes": {
      const types: string[] = [];
      for (const k of Object.keys(params)) if (k.startsWith("InstanceType.")) types.push(params[k]);
      const archOf = (t: string) => (/^(t4g|m6g|c6g|r6g|m7g|c7g|r7g|m8g|c8g|r8g)/.test(t) ? "arm64" : "x86_64");
      const items = types
        .map((t) => `<item><instanceType>${t}</instanceType><vCpuInfo><defaultVCpus>2</defaultVCpus></vCpuInfo><memoryInfo><sizeInMiB>8192</sizeInMiB></memoryInfo><processorInfo><supportedArchitectures><item>${archOf(t)}</item></supportedArchitectures></processorInfo></item>`)
        .join("");
      return { status: 200, body: xmlOk(action, `<instanceTypeSet>${items}</instanceTypeSet>`) };
    }
    case "DescribeImages": {
      return { status: 200, body: xmlOk(action, `<imagesSet><item><imageId>ami-e2e7337</imageId><name>ubuntu-noble-24.04-arm64-server-20261023</name><state>available</state><architecture>arm64</architecture></item></imagesSet>`) };
    }
    case "CreateVolume": {
      const az = params["AvailabilityZone"] || "us-east-1a";
      seq += 1;
      return { status: 200, body: xmlOk(action, `<volumeId>vol-e2e7337-data${seq}</volumeId><size>50</size><availabilityZone>${az}</availabilityZone><state>available</state><volumeType>gp3</volumeType>`) };
    }
    case "AttachVolume":
      return { status: 200, body: xmlOk(action, `<volumeId>${params["VolumeId"]}</volumeId><instanceId>${params["InstanceId"]}</instanceId><device>${params["Device"]}</device><state>attached</state>`) };
    case "DescribeVolumes": {
      const volId = params["VolumeId.1"] || "vol-e2e7337";
      return { status: 200, body: xmlOk(action, `<volumeSet><item><volumeId>${volId}</volumeId><size>50</size><availabilityZone>us-east-1a</availabilityZone><state>in-use</state><volumeType>gp3</volumeType></item></volumeSet>`) };
    }
    case "DeleteVolume":
      return { status: 200, body: xmlOk(action, "") };
    case "DescribeSecurityGroups": {
      return { status: 200, body: xmlOk(action, `<securityGroupInfo><item><ownerId>${ACCOUNT}</ownerId><groupId>sg-e2e7337</groupId><groupName>e2e7337-sg</groupName><groupDescription>e2e7337</groupDescription><vpcId>${VPC_ID}</vpcId><ipPermissions/><ipPermissionsEgress/></item></securityGroupInfo>`) };
    }
    case "DescribeVpcAttribute":
      return { status: 200, body: xmlOk(action, `<vpcId>${VPC_ID}</vpcId><enableDnsSupport><value>true</value></enableDnsSupport>`) };
    case "ModifyInstanceAttribute":
    case "CreateTags":
    case "TerminateInstances":
    case "ModifyVolume":
    case "DescribeInstanceCreditSpecifications":
    case "DescribeInstanceStatus":
      return { status: 200, body: xmlOk(action, `<instanceStatusSet><item><instanceId>${params["InstanceId.1"] || "i-e2e7337"}</instanceId><availabilityZone>us-east-1e</availabilityZone><instanceState><code>16</code><name>running</name></instanceState><systemStatus><status>ok</status></systemStatus><instanceStatus><status>ok</status></instanceStatus></item></instanceStatusSet>`) };
    case "DescribeSecurityGroupRules":
      return { status: 200, body: xmlOk(action, `<securityGroupRuleSet/>`) };
    default:
      return { status: 200, body: xmlOk(action, "") };
  }
}

Bun.serve({
  port: PORT,
  hostname: "127.0.0.1",
  async fetch(req) {
    const url = new URL(req.url);
    if (url.pathname === "/__health") return new Response("ok");
    if (url.pathname === "/__control") {
      const body = await req.json();
      if (body && body.reset) {
        const rest = { ...body };
        delete rest.reset;
        mode = { ...defaultMode(), ...rest };
      } else {
        mode = { ...mode, ...body };
      }
      log({ kind: "control", mode });
      return Response.json({ mode, launched });
    }
    if (url.pathname === "/__mode") return Response.json({ mode, launched });

    const text = req.method === "POST" ? await req.text() : "";
    const params: Record<string, string> = {};
    for (const [k, v] of new URLSearchParams(text)) params[k] = v;
    for (const [k, v] of url.searchParams) params[k] = v;
    const action = params["Action"] || "Unknown";
    const target = params["Target"] || req.headers.get("x-amz-target") || "";
    const awsJson = (req.headers.get("content-type") || "").includes("json") || req.headers.get("x-amz-target") !== null;

    let resp: { status: number; body: string };
    if (awsJson && target) {
      resp = jsonResponse(target) || { status: 200, body: "{}" };
    } else if (action !== "Unknown") {
      const iam = iamResponse(action);
      resp = iam || ec2Response(action, params);
    } else {
      resp = { status: 200, body: "" };
    }
    const interesting: Record<string, string> = {};
    for (const k of Object.keys(params)) {
      if (/^(InstanceType|AvailabilityZone|LocationType)$/.test(k) || /SubnetId$|^Filter\.\d+\.(Name|Value\.\d+)$|^InstanceId\.\d+$|^VolumeId/.test(k)) interesting[k] = params[k];
    }
    log({
      kind: "request",
      method: req.method,
      path: url.pathname,
      action,
      target,
      service: req.headers.get("x-amz-target") || null,
      params: interesting,
      status: resp.status,
      fake_outcome: resp.status === 200 ? "ok" : resp.body.match(/<Code>([^<]+)/)?.[1] || "error",
    });
    const isJson = awsJson && target;
    return new Response(resp.body, {
      status: resp.status,
      headers: { "Content-Type": isJson ? "application/x-amz-json-1.1" : "text/xml; charset=utf-8" },
    });
  },
});
console.log(`fake aws on ${PORT}`);
