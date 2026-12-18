/*
  Copyright 2020 The dNation Kubernetes Monitoring Authors. All Rights Reserved.
  Licensed under the Apache License, Version 2.0 (the "License");
  you may not use this file except in compliance with the License.
  You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

  Unless required by applicable law or agreed to in writing, software
  distributed under the License is distributed on an "AS IS" BASIS,
  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
  See the License for the specific language governing permissions and
  limitations under the License.
*/

/* K8s proxmox dashboard (pve_exporter + node_exporter + smartctl_exporter) */
local grafana = import 'github.com/grafana/grafonnet/gen/grafonnet-latest/main.libsonnet';
local dashboard = grafana.dashboard;
local timeSeriesPanel = grafana.panel.timeSeries;
local statPanel = grafana.panel.stat;
local table = grafana.panel.table;
local fieldOverride = grafana.panel.table.fieldOverride;
local row = grafana.panel.row;
local prometheus = grafana.query.prometheus;

{
  grafanaDashboards+:: {
    proxmox:
      local color = $._config.grafanaDashboards.color;
      local nodeSelector = 'cluster="$cluster", job=~"$job", instance=~"$instance", id=~"node/.*"';
      local storageSelector = 'cluster="$cluster", job=~"$job", instance=~"$instance", id=~"storage/.*"';
      local guestSelector = 'cluster="$cluster", job=~"$job", instance=~"$instance", id=~"(qemu|lxc)/.*"';
      local commonSelector = 'cluster="$cluster", job=~"$job", instance=~"$instance"';
      local osSelector = 'cluster="$cluster", job=~"$node_job", instance=~"$node_instance"';
      local smartctlSelector = 'cluster="$cluster", instance=~"$node_instance"';
      local versionSelector = 'cluster="$cluster", job=~"$job", id=~"node/.*"';
      local blackboxSelector = 'cluster="$cluster", id=~"node/.*"';
      local oomSelector = 'cluster="$cluster"';
      local guestOsSelector = 'cluster="$cluster", job="pve-guest"';

      local promTarget(expr, legendFormat=null, instant=false) =
        prometheus.withExpr(expr)
        + (if legendFormat != null then prometheus.withLegendFormat(legendFormat) else {})
        + (if instant then prometheus.withInstant(true) else {});

      local tableTarget(expr, legendFormat=null) =
        prometheus.withExpr(expr) + prometheus.withFormat('table') + prometheus.withInstant(true)
        + (if legendFormat != null then prometheus.withLegendFormat(legendFormat) else {});

      local statBase(title, expr, steps, mapOptions=null, unit='none', desc=null, legendFormat=null, textMode=null) =
        statPanel.new(title)
        + statPanel.queryOptions.withDatasource('prometheus', '$datasource')
        + statPanel.standardOptions.withUnit(unit)
        + statPanel.options.withColorMode('background')
        + statPanel.options.withGraphMode('none')
        + statPanel.options.reduceOptions.withCalcs(['lastNotNull'])
        + statPanel.standardOptions.thresholds.withMode('absolute')
        + statPanel.standardOptions.thresholds.withSteps(steps)
        + (if mapOptions != null then statPanel.standardOptions.withMappings([{ type: 'value', options: mapOptions }]) else {})
        + (if desc != null then statPanel.panelOptions.withDescription(desc) else {})
        + (if textMode != null then statPanel.options.withTextMode(textMode) else {})
        + statPanel.queryOptions.withTargets([promTarget(expr, legendFormat, instant=true)]);

      local timeSeriesBase(title, targets, labelY1=null, unit=null, decimals=null, min=null, max=null, desc=null, thresholdSteps=null) =
        timeSeriesPanel.new(title)
        + timeSeriesPanel.queryOptions.withDatasource('prometheus', '$datasource')
        + timeSeriesPanel.fieldConfig.defaults.custom.withShowPoints('never')
        + timeSeriesPanel.fieldConfig.defaults.custom.withFillOpacity(10)
        + (if labelY1 != null then timeSeriesPanel.fieldConfig.defaults.custom.withAxisLabel(labelY1) else {})
        + (if unit != null then timeSeriesPanel.standardOptions.withUnit(unit) else {})
        + (if decimals != null then timeSeriesPanel.standardOptions.withDecimals(decimals) else {})
        + (if min != null then timeSeriesPanel.standardOptions.withMin(min) else {})
        + (if max != null then timeSeriesPanel.standardOptions.withMax(max) else {})
        + (if desc != null then timeSeriesPanel.panelOptions.withDescription(desc) else {})
        + (if thresholdSteps != null then
             timeSeriesPanel.fieldConfig.defaults.custom.thresholdsStyle.withMode('dashed')
             + timeSeriesPanel.standardOptions.thresholds.withMode('absolute')
             + timeSeriesPanel.standardOptions.thresholds.withSteps(thresholdSteps)
           else {})
        + timeSeriesPanel.queryOptions.withTargets(targets);

      local commonHidden = ['job', '__name__', 'Time', 'cluster', 'container', 'endpoint', 'namespace', 'pod', 'prometheus', 'prometheus_replica', 'service', 'instance', 'id', 'platform', 'receive', 'replica', 'tenant_id'];

      local hide(name) =
        fieldOverride.byName.new(name)
        + fieldOverride.byName.withProperty('custom.hidden', true);

      local rename(name, disp) =
        fieldOverride.byName.new(name)
        + fieldOverride.byName.withProperty('displayName', disp);

      local show(name, disp) =
        fieldOverride.byName.new(name)
        + fieldOverride.byName.withProperty('displayName', disp)
        + fieldOverride.byName.withProperty('custom.hidden', false);

      local valueCol(name, disp, unit, decimals=1, width=null) =
        fieldOverride.byName.new(name)
        + fieldOverride.byName.withProperty('displayName', disp)
        + fieldOverride.byName.withProperty('unit', unit)
        + fieldOverride.byName.withProperty('decimals', decimals)
        + (if width != null then fieldOverride.byName.withProperty('custom.width', width) else {});

      local statusCol(name, disp, mapOptions, steps, width, unit=null, decimals=null) =
        fieldOverride.byName.new(name)
        + fieldOverride.byName.withProperty('displayName', disp)
        + fieldOverride.byName.withProperty('mappings', [{ type: 'value', options: mapOptions }])
        + fieldOverride.byName.withProperty('custom.cellOptions', { type: 'color-background' })
        + fieldOverride.byName.withProperty('thresholds', { mode: 'absolute', steps: steps })
        + fieldOverride.byName.withProperty('custom.width', width)
        + (if unit != null then fieldOverride.byName.withProperty('unit', unit) else {})
        + (if decimals != null then fieldOverride.byName.withProperty('decimals', decimals) else {});

      local tableBase(title, desc, overrides, transformations, targets, noValue=null) =
        table.new(title)
        + table.queryOptions.withDatasource('prometheus', '$datasource')
        + (if desc != null then table.panelOptions.withDescription(desc) else {})
        + (if noValue != null then table.standardOptions.withNoValue(noValue) else {})
        + table.standardOptions.withOverrides([hide(n) for n in commonHidden] + overrides)
        + table.queryOptions.withTransformations(transformations)
        + table.queryOptions.withTargets(targets);

      // Table with one row per series and the share of the selected time range
      // it was available. The history is in a separate graph.
      local availabilityTableBase(title, desc, avgExpr, labels) =
        tableBase(title,
                  desc,
                  [
                    fieldOverride.byName.new('Value')
                    + fieldOverride.byName.withProperty('displayName', 'Availability')
                    + fieldOverride.byName.withProperty('unit', 'percent')
                    + fieldOverride.byName.withProperty('decimals', 2)
                    + fieldOverride.byName.withProperty('custom.width', 110)
                    + fieldOverride.byName.withProperty('custom.cellOptions', { type: 'color-background' })
                    + fieldOverride.byName.withProperty('thresholds', { mode: 'absolute', steps: [{ color: color.red, value: null }, { color: color.green, value: 100 }] }),
                  ] + [show(l.name, l.disp) for l in labels],
                  [],
                  [tableTarget(avgExpr)]);

      local upMap = { '0': { text: 'Down', color: color.red }, '1': { text: 'Up', color: color.green }, '-1': { text: '-' } };
      // Same as the ProxmoxStorageUsage alert.
      local usageSteps = [{ color: color.green, value: null }, { color: color.orange, value: 80 }, { color: color.red, value: 90 }];
      local countSteps = [{ color: 'transparent', value: null }];
      local statusSteps = [{ color: color.red, value: null }, { color: color.green, value: 1 }];
      local certSteps = [{ color: color.red, value: null }, { color: color.orange, value: 0 }, { color: color.green, value: 2592000 }];

      local quorumPanel =
        statBase('Cluster quorum',
                 'max(pve_cluster_info{%s, quorate="1"}) OR on() vector(0)' % commonSelector,
                 [{ color: color.red, value: null }, { color: color.green, value: 1 }],
                 { '0': { text: 'No quorum', color: color.red }, '1': { text: 'Quorate', color: color.green } },
                 unit='string',
                 desc='A cluster without quorum cannot start or migrate guests. Reported by the Proxmox cluster status API.');

      // Shows "online / total" as text; the colour comes from the value, the
      // percentage of nodes online. count_values turns both counts into labels
      // for the text, adding 0 keeps the percentage.
      local nodesOnlinePanel =
        statBase('Nodes online',
                 |||
                   (count(pve_up{%(sel)s} == 1) OR on() vector(0)) / count(pve_up{%(sel)s}) * 100
                     + on() group_left(online) (0 * count_values("online", count(pve_up{%(sel)s} == 1) OR on() vector(0)))
                     + on() group_left(total) (0 * count_values("total", count(pve_up{%(sel)s})))
                 ||| % { sel: nodeSelector },
                 [{ color: color.red, value: null }, { color: color.orange, value: 50 }, { color: color.green, value: 100 }],
                 desc='Nodes online in the Proxmox API out of all cluster nodes. Orange when some nodes are down, red when fewer than half are online.',
                 legendFormat='{{online}} / {{total}}',
                 textMode='name');

      local guestsRunningPanel =
        statBase('Guests running',
                 'count(pve_up{%s} == 1) OR on() vector(0)' % guestSelector,
                 countSteps,
                 {});

      local guestsTotalPanel =
        statBase('Guests total',
                 'count(pve_guest_info{%s}) OR on() vector(0)' % commonSelector,
                 countSteps,
                 {});

      local nodesTablePanel =
        tableBase('Nodes',
                  'Cluster members. Uptime comes from the Proxmox node status API, the certificate from a probe of the API on port 8006.',
                  [
                    hide('level'),
                    hide('nodeid'),
                    rename('name', 'Node'),
                    statusCol('Value #A', 'Status', upMap, statusSteps, 90),
                    valueCol('Value #B', 'Uptime', 's', 0, 130),
                    rename('version', 'PVE version'),
                    hide('Value #C'),
                    statusCol('Value #D', 'Cert expiry', {}, certSteps, 120, 's', 1),
                    hide('Value #E'),
                    statusCol('status',
                              'Subscription',
                              { active: { text: 'Active', color: color.green }, notfound: { text: 'None', color: color.orange } },
                              [{ color: color.orange, value: null }],
                              120),
                  ],
                  [{ id: 'merge', options: { reducers: [] } }],
                  [
                    tableTarget('max by (id, name) (pve_up{%s} * on(id) group_left(name) max by (id, name) (pve_node_info{%s}))' % [nodeSelector, commonSelector]),
                    tableTarget('max by (id) (pve_uptime_seconds{%s})' % nodeSelector),
                    tableTarget('max by (id, version) (pve_version_info{%s})' % versionSelector),
                    tableTarget('max by (id) (probe_ssl_earliest_cert_expiry{%s} - time())' % blackboxSelector),
                    // The subscription series carry the node in their own id format;
                    // rewrite it to node/<name> so the row joins.
                    tableTarget('label_replace(max by (id, status) (pve_subscription_status{%s} == 1), "id", "node/$1", "id", "[^/]+/(.*)")' % commonSelector),
                  ]);

      // Node exporter versions of CPU, memory and root filesystem, for the overview.
      local nodeCpuPanel =
        timeSeriesBase('Node CPU usage',
                       [promTarget('(1 - avg by (instance) (rate(node_cpu_seconds_total{mode="idle", %s}[5m]))) * 100' % osSelector, '{{instance}}')],
                       labelY1='CPU',
                       unit='percent',
                       decimals=1,
                       min=0,
                       max=100);

      local nodeMemoryPanel =
        timeSeriesBase('Node memory usage',
                       [promTarget('(1 - node_memory_MemAvailable_bytes{%s} / node_memory_MemTotal_bytes{%s}) * 100' % [osSelector, osSelector], '{{instance}}')],
                       labelY1='Memory',
                       unit='percent',
                       decimals=1,
                       min=0,
                       max=100);

      local nodeDiskPanel =
        timeSeriesBase('Node root filesystem usage',
                       [promTarget('(1 - node_filesystem_avail_bytes{mountpoint="/", %s} / node_filesystem_size_bytes{mountpoint="/", %s}) * 100' % [osSelector, osSelector], '{{instance}}')],
                       labelY1='Used',
                       unit='percent',
                       decimals=1,
                       min=0,
                       max=100,
                       desc='Root filesystem of the node itself, not the storages it serves.');

      local storageTablePanel =
        tableBase('Storages',
                  'Storages as seen by each node. Shared storages (for example Ceph pools) appear once per node. Used % is orange from 80 % and red from 90 %, like the ProxmoxStorageUsage alert.',
                  [
                    rename('storage', 'Storage'),
                    rename('node', 'Node'),
                    rename('plugintype', 'Type'),
                    rename('content', 'Content'),
                    statusCol('Value #A', 'Status', upMap, statusSteps, 90),
                    statusCol('Value #B', 'Shared', { '0': { text: 'Local' }, '1': { text: 'Shared' } }, [{ color: 'transparent', value: null }], 90),
                    valueCol('Value #C', 'Used', 'bytes', 1, 110),
                    valueCol('Value #D', 'Total', 'bytes', 1, 110),
                    statusCol('Value #E', 'Used %', {}, usageSteps, 100, 'percent', 1),
                  ],
                  [{ id: 'merge', options: { reducers: [] } }],
                  [
                    tableTarget('max by (id, storage, node, plugintype, content) (pve_up{%s} * on(id) group_left(storage, node, plugintype, content) max by (id, storage, node, plugintype, content) (pve_storage_info{%s}))' % [storageSelector, commonSelector]),
                    tableTarget('max by (id) (pve_storage_shared{%s})' % storageSelector),
                    tableTarget('max by (id) (pve_disk_usage_bytes{%s})' % storageSelector),
                    tableTarget('max by (id) (pve_disk_size_bytes{%s})' % storageSelector),
                    tableTarget('max by (id) (pve_disk_usage_bytes{%s} / pve_disk_size_bytes{%s}) * 100' % [storageSelector, storageSelector]),
                  ]);

      local storageUsagePanel =
        timeSeriesBase('Storage usage',
                       [promTarget('(pve_disk_usage_bytes{%s} / pve_disk_size_bytes{%s} * on(id) group_left(storage, node) max by (id, storage, node) (pve_storage_info{%s})) * 100' % [storageSelector, storageSelector, commonSelector], '{{node}} / {{storage}}')],
                       labelY1='Usage',
                       unit='percent',
                       decimals=1,
                       min=0,
                       max=100,
                       thresholdSteps=usageSteps);

      local guestsTablePanel =
        tableBase('Guests',
                  "Virtual machines and containers. Empty until the first guest is created on the cluster. OOM killed by host counts processes in the guest killed by the host OOM killer within the selected time range: for a VM that is the VM itself, for a container every process inside it. OOM killed inside counts processes the VM's own kernel killed, and needs node_exporter inside the VM; empty means none is installed.",
                  [
                    rename('name', 'Guest'),
                    rename('type', 'Type'),
                    rename('node', 'Node'),
                    statusCol('Value #A', 'Status', upMap, statusSteps, 90),
                    valueCol('Value #B', 'Cores', 'none', 0, 80),
                    valueCol('Value #C', 'Memory used', 'bytes', 1, 130),
                    valueCol('Value #D', 'Memory total', 'bytes', 1, 130),
                    valueCol('Value #E', 'Disk total', 'bytes', 1, 120),
                    valueCol('Value #F', 'Uptime', 's', 0, 130),
                    statusCol('Value #G', 'Start on boot', { '0': { text: 'No' }, '1': { text: 'Yes' } }, [{ color: 'transparent', value: null }], 120),
                    statusCol('Value #H', 'Backup', { '1': { text: 'Missing', color: color.orange } }, [{ color: 'transparent', value: null }], 100),
                    statusCol('Value #I', 'OOM killed by host', { '0': { text: '-' } }, [{ color: 'transparent', value: null }, { color: color.red, value: 1 }], 150, decimals=0),
                    statusCol('Value #J', 'OOM killed inside', { '0': { text: '-' } }, [{ color: 'transparent', value: null }, { color: color.red, value: 1 }], 140, decimals=0),
                  ],
                  [{ id: 'merge', options: { reducers: [] } }],
                  [
                    tableTarget('max by (id, name, type, node) (pve_up{%s} * on(id) group_left(name, type, node) max by (id, name, type, node) (pve_guest_info{%s}))' % [guestSelector, commonSelector]),
                    tableTarget('max by (id) (pve_cpu_usage_limit{%s})' % guestSelector),
                    tableTarget('max by (id) (pve_memory_usage_bytes{%s})' % guestSelector),
                    tableTarget('max by (id) (pve_memory_size_bytes{%s})' % guestSelector),
                    tableTarget('max by (id) (pve_disk_size_bytes{%s})' % guestSelector),
                    tableTarget('max by (id) (pve_uptime_seconds{%s})' % guestSelector),
                    tableTarget('max by (id) (pve_onboot_status{%s})' % commonSelector),
                    tableTarget('max by (id) (pve_not_backed_up_info{%s})' % commonSelector),
                    tableTarget('round(sum by (id) (increase(pve_guest_oom_kills_total{%s}[$__range]))) and on(id) pve_guest_info{%s}' % [oomSelector, commonSelector]),
                    tableTarget('round(max by (id) (increase(node_vmstat_oom_kill{%s}[$__range]))) and on(id) pve_guest_info{%s}' % [guestOsSelector, commonSelector]),
                  ]);

      // One column per physical CPU; organize puts them in numeric order, the
      // query returns them in no particular order.
      local guestCoresPanel =
        tableBase('Physical cores used by guests',
                  'CPU time each guest (all its threads: vCPUs, I/O, vhost) spent on each physical core of its node, as % of that core, averaged over the selected time range. A guest that is not pinned moves between cores and appears on several; a pinned guest only on its allowed CPUs. The row total is how many cores the guest used. Measured by the pve-guest-cpu service on the nodes; needs a time range of at least a few minutes.',
                  [
                    rename('name', 'Guest'),
                    show('instance', 'Node'),
                    rename('cpus', 'Allowed CPUs'),
                    fieldOverride.byRegexp.new('/^cpu \\d+$/')
                    + fieldOverride.byRegexp.withProperty('unit', 'percent')
                    + fieldOverride.byRegexp.withProperty('decimals', 1)
                    + fieldOverride.byRegexp.withProperty('custom.width', 80)
                    + fieldOverride.byRegexp.withProperty('custom.cellOptions', { type: 'color-background' })
                    + fieldOverride.byRegexp.withProperty('thresholds', { mode: 'absolute', steps: [{ color: 'transparent', value: null }, { color: color.green, value: 1 }, { color: color.orange, value: 75 }, { color: color.red, value: 90 }] }),
                  ],
                  [
                    { id: 'joinByLabels', options: { value: 'cpu', join: ['name', 'instance', 'cpus'] } },
                    { id: 'organize', options: { indexByName: { name: 0, instance: 1, cpus: 2 } + { ['cpu %d' % i]: i + 3 for i in std.range(0, 511) } } },
                  ],
                  [promTarget(|||
                    label_replace(
                      (
                        sum by (id, instance, cpu) (rate(pve_guest_cpu_seconds_total{%(os)s}[$__range])) * 100
                          * on(id, instance) group_left(cpus) max by (id, instance, cpus) (pve_guest_cpu_affinity_info{%(os)s})
                        or on(id, instance, cpu)
                        sum by (id, instance, cpu) (rate(pve_guest_cpu_seconds_total{%(os)s}[$__range])) * 100
                      )
                      * on(id) group_left(name) max by (id, name) (pve_guest_info{%(common)s}),
                      "cpu", "cpu $1", "cpu", "(.*)"
                    )
                  ||| % { os: osSelector, common: commonSelector }, instant=true)]);

      local guestLocksPanel =
        tableBase('Guest locks',
                  'Guests whose configuration is currently locked, for example while a backup, migration or snapshot runs. A lock is normal operation, not a fault.',
                  [show('id', 'Guest'), rename('state', 'Lock'), hide('Value')],
                  [{ id: 'organize', options: { indexByName: { id: 0, state: 1 } } }],
                  [tableTarget('pve_lock_state{%s} == 1' % commonSelector)],
                  noValue='No guest is locked');

      local guestOomPanel =
        timeSeriesBase('Guest OOM kills',
                       [
                         promTarget('round(sum by (id) (increase(pve_guest_oom_kills_total{%s}[5m]))) * on(id) group_left(name, type) max by (id, name, type) (pve_guest_info{%s})' % [oomSelector, commonSelector], '{{name}} ({{type}})'),
                         promTarget('round(max by (id) (increase(node_vmstat_oom_kill{%s}[5m]))) * on(id) group_left(name) max by (id, name) (pve_guest_info{%s})' % [guestOsSelector, commonSelector], '{{name}} inside'),
                       ],
                       labelY1='Kills',
                       decimals=0,
                       min=0,
                       desc='Processes killed by the OOM killer. "(qemu)" and "(lxc)" lines are kills by the host: for a VM that is the VM itself. "inside" lines are kills by the VM\'s own kernel, from node_exporter inside the VM.');

      local guestCpuPanel =
        timeSeriesBase('Guest CPU usage',
                       [promTarget('(pve_cpu_usage_ratio{%s} * on(id) group_left(name, type) max by (id, name, type) (pve_guest_info{%s})) * 100' % [guestSelector, commonSelector], '{{name}} ({{type}})')],
                       labelY1='CPU',
                       unit='percent',
                       decimals=1,
                       min=0);

      local guestCpuPerCorePanel =
        timeSeriesBase('Guest CPU usage per vCPU (inside)',
                       [promTarget('(1 - rate(node_cpu_seconds_total{mode="idle", %s}[5m])) * on(id) group_left(name) max by (id, name) (pve_guest_info{%s}) * 100' % [guestOsSelector, commonSelector], '{{name}} cpu{{cpu}}')],
                       labelY1='CPU',
                       unit='percent',
                       decimals=1,
                       min=0,
                       max=100,
                       desc="Load of each vCPU as the VM's own kernel sees it, from node_exporter inside the VM. Empty when no VM has it installed. These are virtual CPUs: which physical cores they ran on is not visible from inside the guest.");

      local guestCpuPerSocketPanel =
        timeSeriesBase('Guest CPU usage per socket (inside)',
                       [promTarget('avg by (id, package) ((1 - rate(node_cpu_seconds_total{mode="idle", %s}[5m])) * on(id, cpu) group_left(package) max by (id, cpu, package) (node_cpu_info{%s})) * on(id) group_left(name) max by (id, name) (pve_guest_info{%s}) * 100' % [guestOsSelector, guestOsSelector, commonSelector], '{{name}} socket {{package}}')],
                       labelY1='CPU',
                       unit='percent',
                       decimals=1,
                       min=0,
                       max=100,
                       desc="Load averaged over the vCPUs of each virtual socket, from node_exporter inside the VM. The sockets are the VM's configured topology (sockets × cores in the VM config), not the node's physical sockets; a VM with one socket has a single line, the average over all its vCPUs.");

      local guestMemoryPanel =
        timeSeriesBase('Guest memory usage',
                       [
                         promTarget('pve_memory_usage_bytes{%s} * on(id) group_left(name, type) max by (id, name, type) (pve_guest_info{%s})' % [guestSelector, commonSelector], '{{name}} used'),
                         promTarget('pve_memory_size_bytes{%s} * on(id) group_left(name, type) max by (id, name, type) (pve_guest_info{%s})' % [guestSelector, commonSelector], '{{name}} limit'),
                       ],
                       labelY1='Memory',
                       unit='bytes',
                       decimals=1,
                       min=0);

      local guestNetworkPanel =
        timeSeriesBase('Guest network I/O',
                       [
                         promTarget('rate(pve_network_receive_bytes_total{%s}[5m]) * on(id) group_left(name, type) max by (id, name, type) (pve_guest_info{%s})' % [guestSelector, commonSelector], '{{name}} received'),
                         promTarget('rate(pve_network_transmit_bytes_total{%s}[5m]) * on(id) group_left(name, type) max by (id, name, type) (pve_guest_info{%s})' % [guestSelector, commonSelector], '{{name}} sent'),
                       ],
                       labelY1='Throughput',
                       unit='Bps',
                       min=0);

      local guestDiskPanel =
        timeSeriesBase('Guest disk I/O',
                       [
                         promTarget('rate(pve_disk_read_bytes_total{%s}[5m]) * on(id) group_left(name, type) max by (id, name, type) (pve_guest_info{%s})' % [guestSelector, commonSelector], '{{name}} read'),
                         promTarget('rate(pve_disk_written_bytes_total{%s}[5m]) * on(id) group_left(name, type) max by (id, name, type) (pve_guest_info{%s})' % [guestSelector, commonSelector], '{{name}} written'),
                       ],
                       labelY1='Throughput',
                       unit='Bps',
                       min=0);

      local haStatePanel =
        tableBase('HA state',
                  'High availability state of cluster nodes and of the guests managed by HA. Empty when HA is not configured, since no state is active then.',
                  [
                    show('id', 'Resource'),
                    rename('state', 'State'),
                    hide('Value'),
                  ],
                  [{ id: 'organize', options: { indexByName: { id: 0, state: 1 } } }],
                  [tableTarget('pve_ha_state{%s} == 1' % commonSelector)]);

      local replicationPanel =
        tableBase('Replication jobs',
                  'Storage replication jobs between nodes. Empty until a replication job is configured.',
                  [
                    rename('guest', 'Guest'),
                    rename('source', 'Source'),
                    rename('target', 'Target'),
                    rename('type', 'Type'),
                    hide('Value #A'),
                    valueCol('Value #B', 'Duration', 's', 1, 100),
                    valueCol('Value #C', 'Last sync', 'dateTimeAsIso', 0, 170),
                    valueCol('Value #D', 'Last try', 'dateTimeAsIso', 0, 170),
                    valueCol('Value #E', 'Next sync', 'dateTimeAsIso', 0, 170),
                    statusCol('Value #F', 'Failed syncs', { '0': { text: 'none' } }, [{ color: color.green, value: null }, { color: color.red, value: 1 }], 120),
                  ],
                  [{ id: 'merge', options: { reducers: [] } }],
                  [
                    tableTarget('max by (id, guest, source, target, type) (pve_replication_info{%s})' % commonSelector),
                    tableTarget('max by (id) (pve_replication_duration_seconds{%s})' % commonSelector),
                    tableTarget('max by (id) (pve_replication_last_sync_timestamp_seconds{%s}) * 1000' % commonSelector),
                    tableTarget('max by (id) (pve_replication_last_try_timestamp_seconds{%s}) * 1000' % commonSelector),
                    tableTarget('max by (id) (pve_replication_next_sync_timestamp_seconds{%s}) * 1000' % commonSelector),
                    tableTarget('max by (id) (pve_replication_failed_syncs{%s})' % commonSelector),
                  ]);

      local notBackedUpPanel =
        statBase('Guests without backup',
                 'sum(pve_not_backed_up_total{%s}) OR on() vector(-1)' % commonSelector,
                 [{ color: color.green, value: null }, { color: color.orange, value: 1 }],
                 { '-1': { text: '-' } },
                 desc='Guests not covered by any backup job.');

      local corosyncSelector = osSelector;

      local corosyncQuoratePanel =
        statBase('Quorum',
                 'min(corosync_quorate{%s}) OR on() vector(0)' % corosyncSelector,
                 statusSteps,
                 { '0': { text: 'No quorum', color: color.red }, '1': { text: 'Quorate', color: color.green } },
                 unit='string',
                 desc='Quorum as corosync reports it on each node; shows the worst node. Without quorum /etc/pve is read-only and nodes with HA services reboot after 60 s.');

      local corosyncLinksDownPanel =
        statBase('Links down',
                 'count(corosync_link_connected{%s} == 0) OR on() vector(0)' % corosyncSelector,
                 [{ color: color.green, value: null }, { color: color.red, value: 1 }],
                 {},
                 desc='Corosync links that are down at this moment, counted from every node. An outage between two nodes is seen by both of them.');

      local corosyncFlapsPanel =
        statBase('Link flaps',
                 'round(sum(increase(corosync_link_down_total{%s}[$__range])))' % corosyncSelector,
                 [{ color: color.green, value: null }, { color: color.orange, value: 1 }],
                 {},
                 desc='Times a corosync link went down within the selected time range, counted from every node. Short outages fall between two scrapes, so only this counter shows them.');

      local corosyncTokenLossPanel =
        statBase('Token losses',
                 'round(max(sum by (instance) (increase(corosync_token_lost_total{%s}[$__range]))))' % corosyncSelector,
                 [{ color: color.green, value: null }, { color: color.orange, value: 1 }],
                 {},
                 desc='Times the cluster lost its token and re-formed its membership within the selected time range. Every node counts the same event, so the highest node is shown.');

      local corosyncRetransmitsPanel =
        statBase('Retransmits',
                 'round(max(increase(corosync_retransmits_total{%s}[$__range])))' % corosyncSelector,
                 [{ color: color.green, value: null }, { color: color.orange, value: 1 }],
                 {},
                 desc='Cluster messages that had to be sent again within the selected time range, highest node. A sign of packet loss on the corosync network.');

      local corosyncNodesPanel =
        tableBase('Corosync per node',
                  "Each node's own view of the cluster. The views differ only when the network splits, which is exactly when they matter.",
                  [
                    show('instance', 'Node'),
                    statusCol('Value #A', 'Corosync', { '0': { text: 'Down', color: color.red }, '1': { text: 'Up', color: color.green } }, statusSteps, 90),
                    statusCol('Value #B', 'Quorum', { '0': { text: 'No quorum', color: color.red }, '1': { text: 'Quorate', color: color.green } }, statusSteps, 110),
                    valueCol('Value #C', 'Members', 'none', 0, 90),
                    valueCol('Value #D', 'Votes present', 'none', 0, 120),
                    valueCol('Value #E', 'Votes needed', 'none', 0, 120),
                    valueCol('Value #F', 'Votes expected', 'none', 0, 130),
                    valueCol('Value #G', 'Token round time', 's', 3, 140),
                    valueCol('Value #H', 'Token timeout', 's', 2, 120),
                    valueCol('Value #I', 'Backlog', 'none', 0, 90),
                  ],
                  [{ id: 'merge', options: { reducers: [] } }],
                  [
                    tableTarget('max by (instance) (corosync_up{%s})' % corosyncSelector),
                    tableTarget('max by (instance) (corosync_quorate{%s})' % corosyncSelector),
                    tableTarget('count by (instance) (corosync_member_votes{%s})' % corosyncSelector),
                    tableTarget('max by (instance) (corosync_quorum_votes{%s, type="total"})' % corosyncSelector),
                    tableTarget('max by (instance) (corosync_quorum_votes{%s, type="quorum"})' % corosyncSelector),
                    tableTarget('max by (instance) (corosync_quorum_votes{%s, type="expected"})' % corosyncSelector),
                    tableTarget('max by (instance) (corosync_token_round_time_seconds{%s})' % corosyncSelector),
                    tableTarget('max by (instance) (corosync_token_timeout_seconds{%s})' % corosyncSelector),
                    tableTarget('max by (instance) (corosync_backlog{%s})' % corosyncSelector),
                  ]);

      local corosyncLinksPanel =
        tableBase('Corosync links',
                  "Every link from each node to each peer. Network is the corosync link number: 0 for the first corosync network (link0), 1 for a redundant second one, and so on. Latency is knet's average over its last 2048 pings, so it shows the level, not short spikes; Proxmox VE requires under 5 ms. Flaps are counted within the selected time range.",
                  [
                    show('instance', 'From'),
                    rename('peer', 'To'),
                    rename('link', 'Network'),
                    hide('peer_id'),
                    statusCol('Value #A', 'Status', upMap, statusSteps, 90),
                    statusCol('Value #B', 'Latency', {}, [{ color: color.green, value: null }, { color: color.orange, value: 0.004 }, { color: color.red, value: 0.005 }], 110, 's', 2),
                    statusCol('Value #C', 'Flaps', { '0': { text: '-' } }, [{ color: 'transparent', value: null }, { color: color.orange, value: 1 }], 90, decimals=0),
                  ],
                  [
                    { id: 'merge', options: { reducers: [] } },
                    { id: 'organize', options: { indexByName: { instance: 0, peer: 1, link: 2, 'Value #A': 3, 'Value #B': 4, 'Value #C': 5 } } },
                  ],
                  [
                    tableTarget('max by (instance, peer, peer_id, link) (corosync_link_connected{%s})' % corosyncSelector),
                    tableTarget('max by (instance, peer, peer_id, link) (corosync_link_latency_seconds{%s})' % corosyncSelector),
                    tableTarget('round(max by (instance, peer, peer_id, link) (increase(corosync_link_down_total{%s}[$__range])))' % corosyncSelector),
                  ]);

      local corosyncLatencyPanel =
        timeSeriesBase('Corosync link latency',
                       [promTarget('max by (instance, peer, link) (corosync_link_latency_seconds{%s})' % corosyncSelector, '{{instance}} → {{peer}} (link {{link}})')],
                       labelY1='Latency',
                       unit='s',
                       min=0,
                       desc='Round-trip time between nodes, averaged by knet over its last 2048 pings. Proxmox VE requires under 5 ms. A rising line over hours or days means the corosync network is getting worse.');

      local corosyncTokenRoundPanel =
        timeSeriesBase('Token round time',
                       [promTarget('max by (instance) (corosync_token_round_time_seconds{%s})' % corosyncSelector, '{{instance}}')],
                       labelY1='Time',
                       unit='s',
                       min=0,
                       desc='Mean time for the token to pass around all nodes. Compare with the token timeout in the per-node table: the closer it gets, the less margin is left before a token loss.');

      local corosyncFlapsTimePanel =
        timeSeriesBase('Link flaps',
                       [promTarget('round(sum by (instance, peer) (increase(corosync_link_down_total{%s}[5m])))' % corosyncSelector, '{{instance}} → {{peer}}')],
                       labelY1='Flaps',
                       decimals=0,
                       min=0,
                       desc='Times a link went down, per pair of nodes, in 5 minute windows.');

      local corosyncTokenLossTimePanel =
        timeSeriesBase('Token losses',
                       [promTarget('round(sum by (instance) (increase(corosync_token_lost_total{%s}[5m])))' % corosyncSelector, '{{instance}}')],
                       labelY1='Losses',
                       decimals=0,
                       min=0,
                       desc='Times the cluster lost its token and re-formed its membership, per node, in 5 minute windows.');

      local corosyncRetransmitsTimePanel =
        timeSeriesBase('Retransmits',
                       [promTarget('round(max by (instance) (increase(corosync_retransmits_total{%s}[5m])))' % corosyncSelector, '{{instance}}')],
                       labelY1='Messages',
                       decimals=0,
                       min=0,
                       desc='Cluster messages that had to be sent again, per node, in 5 minute windows. Points to packet loss on the corosync network.');

      local corosyncBacklogPanel =
        timeSeriesBase('Backlog',
                       [promTarget('max by (instance) (corosync_backlog{%s})' % corosyncSelector, '{{instance}}')],
                       labelY1='Messages',
                       decimals=0,
                       min=0,
                       desc='Average number of cluster messages waiting to be sent. Normally 0; a sustained non-zero value means corosync cannot keep up.');

      local osLoadPanel =
        timeSeriesBase('Load 1m',
                       [promTarget('node_load1{%s}' % osSelector, '{{instance}}')],
                       labelY1='Load',
                       min=0);

      local osOomPanel =
        timeSeriesBase('OOM kills',
                       [promTarget('round(increase(node_vmstat_oom_kill{%s}[5m]))' % osSelector, '{{instance}}')],
                       labelY1='Kills',
                       decimals=0,
                       min=0);

      local osCpuPerCorePanel =
        timeSeriesBase('CPU usage per core',
                       [promTarget('(1 - rate(node_cpu_seconds_total{mode="idle", %s}[5m])) * 100' % osSelector, '{{instance}} cpu{{cpu}}')],
                       labelY1='CPU',
                       unit='percent',
                       decimals=1,
                       min=0,
                       max=100);

      local osCpuPerSocketPanel =
        timeSeriesBase('CPU usage per socket',
                       [promTarget('avg by (instance, package) ((1 - rate(node_cpu_seconds_total{mode="idle", %s}[5m])) * on(instance, cpu) group_left(package) max by (instance, cpu, package) (node_cpu_info{%s})) * 100' % [osSelector, osSelector], '{{instance}} socket {{package}}')],
                       labelY1='CPU',
                       unit='percent',
                       decimals=1,
                       min=0,
                       max=100);

      local osFilesystemPanel =
        timeSeriesBase('Filesystem usage',
                       [promTarget('(1 - node_filesystem_avail_bytes{fstype!~"tmpfs|ramfs", %s} / node_filesystem_size_bytes{fstype!~"tmpfs|ramfs", %s}) * 100' % [osSelector, osSelector], '{{instance}} {{mountpoint}}')],
                       labelY1='Used',
                       unit='percent',
                       decimals=1,
                       min=0,
                       max=100);

      local osDiskIOPanel =
        timeSeriesBase('Disk I/O',
                       [
                         promTarget('rate(node_disk_read_bytes_total{%s}[5m])' % osSelector, '{{instance}} {{device}} read'),
                         promTarget('rate(node_disk_written_bytes_total{%s}[5m])' % osSelector, '{{instance}} {{device}} written'),
                       ],
                       labelY1='Throughput',
                       unit='Bps',
                       min=0);

      local osNetworkPanel =
        timeSeriesBase('Network I/O',
                       [
                         promTarget('rate(node_network_receive_bytes_total{device!~"lo", %s}[5m])' % osSelector, '{{instance}} {{device}} received'),
                         promTarget('rate(node_network_transmit_bytes_total{device!~"lo", %s}[5m])' % osSelector, '{{instance}} {{device}} sent'),
                       ],
                       labelY1='Throughput',
                       unit='Bps',
                       min=0);

      local smartDevicesPanel =
        statBase('Monitored disks',
                 'sum(smartctl_devices{%s}) OR on() vector(-1)' % smartctlSelector,
                 countSteps,
                 { '-1': { text: '-' } },
                 desc='Disks discovered by smartctl_exporter across all nodes. Virtual disks do not expose SMART, so this is 0 on VM based test clusters.');

      local smartIssuesPanel =
        statBase('Disks failing SMART',
                 'count(smartctl_device_smart_status{%s} == 0) OR on() vector(0)' % smartctlSelector,
                 [{ color: color.green, value: null }, { color: color.red, value: 1 }],
                 {},
                 desc='Disks whose overall SMART self-assessment is failed. 0 also when no SMART capable disks are present.');

      local smartTablePanel =
        tableBase('Disks',
                  'SMART overview per disk: overall health, current temperature and the NVMe wearout (percentage used) estimate.',
                  [
                    show('instance', 'Node'),
                    rename('device', 'Device'),
                    statusCol('Value #A',
                              'SMART status',
                              { '0': { text: 'Failed', color: color.red }, '1': { text: 'Passed', color: color.green } },
                              statusSteps,
                              110),
                    valueCol('Value #B', 'Temperature', 'celsius', 0, 110),
                    valueCol('Value #C', 'Wearout used', 'percent', 0, 110),
                  ],
                  [{ id: 'merge', options: { reducers: [] } }],
                  [
                    tableTarget('max by (instance, device) (smartctl_device_smart_status{%s})' % smartctlSelector),
                    tableTarget('max by (instance, device) (smartctl_device_temperature{temperature_type="current", %s})' % smartctlSelector),
                    tableTarget('max by (instance, device) (smartctl_device_percentage_used{%s})' % smartctlSelector),
                  ]);

      local smartTemperaturePanel =
        timeSeriesBase('Disk temperature',
                       [promTarget('smartctl_device_temperature{temperature_type="current", %s}' % smartctlSelector, '{{instance}} {{device}}')],
                       labelY1='Temperature',
                       unit='celsius',
                       decimals=0,
                       min=0);

      local smartWearoutPanel =
        timeSeriesBase('Disk wearout (percentage used)',
                       [promTarget('smartctl_device_percentage_used{%s}' % smartctlSelector, '{{instance}} {{device}}')],
                       labelY1='Used',
                       unit='percent',
                       decimals=0,
                       min=0,
                       max=100,
                       desc='NVMe endurance estimate: 100 % means the rated write endurance is exhausted.');

      local corosyncAvgLatencyPanel =
        statBase('Corosync avg. latency',
                 'avg(corosync_link_latency_seconds{%s}) OR on() vector(-1)' % corosyncSelector,
                 [{ color: color.green, value: null }, { color: color.orange, value: 0.004 }, { color: color.red, value: 0.005 }],
                 { '-1': { text: '-' } },
                 unit='s',
                 desc='Average latency of all corosync links. Proxmox VE requires under 5 ms. A single slow link can hide in the average; the ProxmoxCorosyncLinkLatency alert checks every link.');

      local apiAvailabilityPanel =
        availabilityTableBase('PVE API availability',
                              'Share of the selected time range the PVE API (port 8006) of each node answered, as seen from any node. Red below 100 %.',
                              'avg_over_time((max by (instance) (probe_success{%s}))[$__range:1m]) * 100' % blackboxSelector,
                              [{ name: 'instance', disp: 'PVE node' }]);

      local apiAvailabilityTimePanel =
        timeSeriesBase('PVE API availability over time',
                       [promTarget('max by (instance) (probe_success{%s}) * 100' % blackboxSelector, '{{instance}}')],
                       labelY1='Available',
                       unit='percent',
                       min=0,
                       max=100,
                       desc='Whether the PVE API (port 8006) of each node answered, as seen from any node. 0 % means no node reached it.');

      // Resources of the nodes (node_exporter) against what the running guests
      // were given (PVE), per node plus a "Cluster" row.
      local utilization = {
        cpuTotal: 'count by (instance) (node_cpu_seconds_total{mode="idle", %s})' % osSelector,
        memTotal: 'max by (instance) (node_memory_MemTotal_bytes{%s})' % osSelector,
        // Limits of the running guests, summed per node. The PVE node name is the
        // node_exporter instance. Nodes without running guests get 0.
        provisioned(metric, total):
          |||
            sum by (instance) (label_replace(
              max by (id) (%(metric)s{%(guest)s})
                * on(id) group_left(node) max by (id, node) (pve_guest_info{%(common)s})
                and on(id) (pve_up{%(guest)s} == 1),
              "instance", "$1", "node", "(.*)"))
            or on(instance) (0 * %(total)s)
          ||| % { metric: metric, total: total, guest: guestSelector, common: commonSelector },
        withCluster(perNode, cluster): '(%s) or label_replace(%s, "instance", "Cluster", "", "")' % [perNode, cluster],
        abs(total, prov): self.withCluster('(%s) - (%s)' % [total, prov], 'sum(%s) - sum(%s)' % [total, prov]),
        rel(total, prov): self.withCluster('((%s) - (%s)) / (%s) * 100' % [total, prov, total], '(sum(%s) - sum(%s)) / sum(%s) * 100' % [total, prov, total]),
        sum(expr): self.withCluster(expr, 'sum(%s)' % expr),
      };
      local cpuProv = utilization.provisioned('pve_cpu_usage_limit', utilization.cpuTotal);
      local memProv = utilization.provisioned('pve_memory_size_bytes', utilization.memTotal);
      local availSteps = [{ color: color.red, value: null }, { color: color.orange, value: 0 }, { color: color.green, value: 10 }];

      local clusterUtilizationPanel =
        tableBase('Cluster utilization',
                  'Cores and memory of each node (node_exporter) against what the guests running on it were given (cores and maximum memory from the guest configuration). Available is total minus provisioned: orange below 10 % of the total, red when the node is overcommitted. The Cluster row sums all nodes.',
                  [
                    show('instance', 'Node'),
                    valueCol('Value #A', 'CPU total', 'none', 0, 100),
                    valueCol('Value #B', 'CPU provisioned', 'none', 0, 130),
                    valueCol('Value #C', 'CPU available', 'none', 0, 120),
                    statusCol('Value #D', 'CPU available %', {}, availSteps, 130, 'percent', 0),
                    valueCol('Value #E', 'Memory total', 'bytes', 1, 120),
                    valueCol('Value #F', 'Memory provisioned', 'bytes', 1, 150),
                    valueCol('Value #G', 'Memory available', 'bytes', 1, 140),
                    statusCol('Value #H', 'Memory available %', {}, availSteps, 150, 'percent', 0),
                  ],
                  [
                    { id: 'merge', options: { reducers: [] } },
                    { id: 'organize', options: { indexByName: { instance: 0 } } },
                  ],
                  [
                    tableTarget(utilization.sum(utilization.cpuTotal)),
                    tableTarget(utilization.sum(cpuProv)),
                    tableTarget(utilization.abs(utilization.cpuTotal, cpuProv)),
                    tableTarget(utilization.rel(utilization.cpuTotal, cpuProv)),
                    tableTarget(utilization.sum(utilization.memTotal)),
                    tableTarget(utilization.sum(memProv)),
                    tableTarget(utilization.abs(utilization.memTotal, memProv)),
                    tableTarget(utilization.rel(utilization.memTotal, memProv)),
                  ]);

      local clusterCpuPanel =
        timeSeriesBase('Cluster CPU usage',
                       [promTarget('(1 - avg(rate(node_cpu_seconds_total{mode="idle", %s}[5m]))) * 100' % osSelector, 'cluster')],
                       labelY1='CPU',
                       unit='percent',
                       decimals=1,
                       min=0,
                       max=100,
                       desc='CPU usage of all cores of all nodes together.');

      local clusterMemoryPanel =
        timeSeriesBase('Cluster memory usage',
                       [promTarget('(1 - sum(node_memory_MemAvailable_bytes{%s}) / sum(node_memory_MemTotal_bytes{%s})) * 100' % [osSelector, osSelector], 'cluster')],
                       labelY1='Memory',
                       unit='percent',
                       decimals=1,
                       min=0,
                       max=100,
                       desc='Memory usage of all nodes together.');

      local chronySelector = 'cluster="$cluster", job="chrony-exporter", instance=~"$node_instance"';

      // Same calculation as the ProxmoxTimeOffset alert, with a sign.
      local chronyDeviationPanel =
        timeSeriesBase('Node deviation from cluster time',
                       [promTarget(|||
                         1000 * (
                           quantile(0.5, max by (instance) (chrony_tracking_system_time_seconds{%(sel)s}))
                           - on() group_right max by (instance) (chrony_tracking_system_time_seconds{%(sel)s})
                         )
                       ||| % { sel: chronySelector }, '{{instance}}')],
                       labelY1='Deviation',
                       unit='ms',
                       decimals=1,
                       desc='How far the clock of each node is from the cluster time, the median of all nodes (chrony). Positive means the clock is ahead. The median is used rather than the average, so one wrong node does not pull the cluster time towards itself. The ProxmoxTimeOffset alert uses the same value.');

      local chronySourcesPanel =
        availabilityTableBase('NTP source availability',
                              'Average reachability of each time source configured in chrony on each node over the selected time range: the share of polls that got an answer. Red below 100 %.',
                              'avg_over_time((max by (instance, source_address, source_name) (chrony_sources_reachability_ratio{%s}))[$__range:1m]) * 100' % chronySelector,
                              [{ name: 'instance', disp: 'Node' }, { name: 'source_name', disp: 'Source' }, { name: 'source_address', disp: 'Address' }]);

      local chronySourcesTimePanel =
        timeSeriesBase('NTP source availability over time',
                       [promTarget('max by (instance, source_address, source_name) (chrony_sources_reachability_ratio{%s}) * 100' % chronySelector, '{{instance}} {{source_name}}')],
                       labelY1='Reachable',
                       unit='percent',
                       min=0,
                       max=100,
                       desc='Reachability of each time source in chrony on each node: the share of the last 8 polls that got an answer. Chrony polls every 1 to 17 minutes, so a drop shows slowly.');

      // Collapsed sections keep their panels inside the row.
      local section(title, y, collapsed=true) =
        row.new(title) + row.withCollapsed(collapsed) + { gridPos: { x: 0, y: y, w: 24, h: 1 } };

      local panels = [
        section('Overview', 0, collapsed=false),
        quorumPanel { gridPos: { x: 0, y: 1, w: 5, h: 4 } },
        nodesOnlinePanel { gridPos: { x: 5, y: 1, w: 5, h: 4 } },
        smartIssuesPanel { gridPos: { x: 10, y: 1, w: 5, h: 4 } },
        notBackedUpPanel { gridPos: { x: 15, y: 1, w: 5, h: 4 } },
        corosyncAvgLatencyPanel { gridPos: { x: 20, y: 1, w: 4, h: 4 } },
        nodesTablePanel { gridPos: { x: 0, y: 5, w: 24, h: 7 } },
        nodeCpuPanel { gridPos: { x: 0, y: 12, w: 8, h: 7 } },
        nodeMemoryPanel { gridPos: { x: 8, y: 12, w: 8, h: 7 } },
        nodeDiskPanel { gridPos: { x: 16, y: 12, w: 8, h: 7 } },
        storageTablePanel { gridPos: { x: 0, y: 19, w: 24, h: 8 } },
        storageUsagePanel { gridPos: { x: 0, y: 27, w: 24, h: 7 } },

        section('PVE details', 34)
        + row.withPanels([
          guestsTablePanel { gridPos: { x: 0, y: 35, w: 20, h: 8 } },
          guestsRunningPanel { gridPos: { x: 20, y: 35, w: 4, h: 4 } },
          guestsTotalPanel { gridPos: { x: 20, y: 39, w: 4, h: 4 } },
          guestCoresPanel { gridPos: { x: 0, y: 43, w: 24, h: 8 } },
          guestCpuPanel { gridPos: { x: 0, y: 51, w: 12, h: 7 } },
          guestMemoryPanel { gridPos: { x: 12, y: 51, w: 12, h: 7 } },
          guestNetworkPanel { gridPos: { x: 0, y: 58, w: 12, h: 7 } },
          guestDiskPanel { gridPos: { x: 12, y: 58, w: 12, h: 7 } },
          guestLocksPanel { gridPos: { x: 0, y: 65, w: 12, h: 6 } },
          guestOomPanel { gridPos: { x: 12, y: 65, w: 12, h: 6 } },
          guestCpuPerCorePanel { gridPos: { x: 0, y: 71, w: 12, h: 7 } },
          guestCpuPerSocketPanel { gridPos: { x: 12, y: 71, w: 12, h: 7 } },
          haStatePanel { gridPos: { x: 0, y: 78, w: 12, h: 7 } },
          replicationPanel { gridPos: { x: 12, y: 78, w: 12, h: 7 } },
          apiAvailabilityPanel { gridPos: { x: 0, y: 85, w: 12, h: 7 } },
          apiAvailabilityTimePanel { gridPos: { x: 12, y: 85, w: 12, h: 7 } },
        ]),

        section('Cluster utilization', 92)
        + row.withPanels([
          clusterUtilizationPanel { gridPos: { x: 0, y: 93, w: 24, h: 8 } },
          clusterCpuPanel { gridPos: { x: 0, y: 101, w: 12, h: 7 } },
          clusterMemoryPanel { gridPos: { x: 12, y: 101, w: 12, h: 7 } },
        ]),

        section('Node details', 108)
        + row.withPanels([
          osCpuPerCorePanel { gridPos: { x: 0, y: 109, w: 8, h: 7 } },
          osCpuPerSocketPanel { gridPos: { x: 8, y: 109, w: 8, h: 7 } },
          osLoadPanel { gridPos: { x: 16, y: 109, w: 8, h: 7 } },
          osFilesystemPanel { gridPos: { x: 0, y: 116, w: 12, h: 7 } },
          osDiskIOPanel { gridPos: { x: 12, y: 116, w: 12, h: 7 } },
          osNetworkPanel { gridPos: { x: 0, y: 123, w: 12, h: 7 } },
          osOomPanel { gridPos: { x: 12, y: 123, w: 12, h: 7 } },
          smartDevicesPanel { gridPos: { x: 0, y: 130, w: 4, h: 6 } },
          smartIssuesPanel { gridPos: { x: 4, y: 130, w: 4, h: 6 } },
          smartTablePanel { gridPos: { x: 8, y: 130, w: 16, h: 6 } },
          smartTemperaturePanel { gridPos: { x: 0, y: 136, w: 12, h: 7 } },
          smartWearoutPanel { gridPos: { x: 12, y: 136, w: 12, h: 7 } },
        ]),

        section('Corosync details', 143)
        + row.withPanels([
          corosyncQuoratePanel { gridPos: { x: 0, y: 144, w: 5, h: 4 } },
          corosyncLinksDownPanel { gridPos: { x: 5, y: 144, w: 5, h: 4 } },
          corosyncFlapsPanel { gridPos: { x: 10, y: 144, w: 5, h: 4 } },
          corosyncTokenLossPanel { gridPos: { x: 15, y: 144, w: 5, h: 4 } },
          corosyncRetransmitsPanel { gridPos: { x: 20, y: 144, w: 4, h: 4 } },
          corosyncNodesPanel { gridPos: { x: 0, y: 148, w: 12, h: 7 } },
          corosyncLinksPanel { gridPos: { x: 12, y: 148, w: 12, h: 7 } },
          corosyncLatencyPanel { gridPos: { x: 0, y: 155, w: 12, h: 7 } },
          corosyncTokenRoundPanel { gridPos: { x: 12, y: 155, w: 12, h: 7 } },
          corosyncFlapsTimePanel { gridPos: { x: 0, y: 162, w: 6, h: 7 } },
          corosyncTokenLossTimePanel { gridPos: { x: 6, y: 162, w: 6, h: 7 } },
          corosyncRetransmitsTimePanel { gridPos: { x: 12, y: 162, w: 6, h: 7 } },
          corosyncBacklogPanel { gridPos: { x: 18, y: 162, w: 6, h: 7 } },
        ]),

        section('Chrony details', 169)
        + row.withPanels([
          chronyDeviationPanel { gridPos: { x: 0, y: 170, w: 12, h: 8 } },
          chronySourcesPanel { gridPos: { x: 12, y: 170, w: 12, h: 8 } },
          chronySourcesTimePanel { gridPos: { x: 0, y: 178, w: 24, h: 8 } },
        ]),
      ];

      dashboard.new('Proxmox VE')
      + dashboard.withUid($._config.grafanaDashboards.ids.proxmox)
      + dashboard.withTags($._config.grafanaDashboards.tags.k8sApps)
      + dashboard.withEditable($._config.grafanaDashboards.editable)
      + dashboard.withRefresh($._config.grafanaDashboards.refresh)
      + dashboard.time.withFrom($._config.grafanaDashboards.time_from)
      + $._config.grafanaDashboards.tooltip
      + dashboard.withTimezone('browser')
      + dashboard.withVariables([
        $.grafanaTemplates.datasourceTemplate(),
        $.grafanaTemplates.clusterTemplate('label_values(pve_up, cluster)'),
        $.grafanaTemplates.jobTemplate('label_values(pve_up{cluster="$cluster"}, job)'),
        $.grafanaTemplates.instanceTemplate('label_values(pve_up{cluster="$cluster", job=~"$job"}, instance)'),
        $.grafanaTemplates.baseTemplate('node_job', 'Node Exporter Job', 'label_values(node_uname_info{cluster="$cluster"}, job)'),
        $.grafanaTemplates.baseTemplate('node_instance', 'Node Exporter Instance', 'label_values(node_uname_info{cluster="$cluster", job=~"$node_job"}, instance)'),
      ])
      + dashboard.withPanels(panels),
  },
}
