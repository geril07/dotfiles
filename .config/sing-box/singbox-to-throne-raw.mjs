#!/usr/bin/env node
// Convert a sing-box config template into a Throne raw routing profile.
//
// Throne builds the core, DNS, inbounds and outbounds itself. A raw profile
// only carries the sing-box `route` object, and outbound tags are replaced by
// Throne ids: -1 proxy, -2 direct, -3 block, -5 warp-bypass, positive profile id.
//
// Runtime options Throne owns (`find_process`, `auto_detect_interface`) are
// dropped: Throne adds them from its stats and TUN settings.
//
// Usage:
//   node singbox-to-throne-raw.mjs [input.json] [output.json]
// Defaults: template.json -> throne-raw.json in this directory.

import { readFileSync, writeFileSync } from "node:fs";
import { dirname, isAbsolute, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const inputPath = resolve(process.argv[2] ?? resolve(HERE, "template.json"));
const outputPath = resolve(process.argv[3] ?? resolve(HERE, "throne-raw.json"));

const OUTBOUND_IDS = new Map([
  ["proxy", -1],
  ["direct", -2],
  ["block", -3],
  ["reject", -3],
  ["warp-bypass", -5],
]);

// Outbounds that are the tunnel itself in a standalone config. Throne always
// provides the selected profile as `proxy`, so a single one maps to -1.
const PROXY_TYPES = new Set([
  "anytls",
  "http",
  "hysteria",
  "hysteria2",
  "juicity",
  "mieru",
  "naive",
  "shadowtls",
  "shadowsocks",
  "shadowsocksr",
  "socks",
  "ssh",
  "tor",
  "trojan",
  "tuic",
  "vless",
  "vmess",
  "wireguard",
]);

const notes = [];
const errors = [];

function note(message) {
  notes.push(message);
}

function fail(message) {
  errors.push(message);
}

function isObject(value) {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

function readConfig(path) {
  let text;
  try {
    text = readFileSync(path, "utf8");
  } catch (error) {
    fail(`cannot read ${path}: ${error.message}`);
    return undefined;
  }
  try {
    const config = JSON.parse(text);
    if (!isObject(config)) {
      fail(`${path}: top-level JSON must be an object`);
      return undefined;
    }
    return config;
  } catch (error) {
    fail(`${path}: invalid JSON: ${error.message}`);
    return undefined;
  }
}

function collectOutbounds(config) {
  const byTag = new Map();
  const proxyTags = new Set();
  const outbounds = config.outbounds;
  if (outbounds === undefined) return { byTag, proxyTags };
  if (!Array.isArray(outbounds)) {
    fail("outbounds: expected an array");
    return { byTag, proxyTags };
  }
  for (const [index, outbound] of outbounds.entries()) {
    if (!isObject(outbound)) {
      fail(`outbounds[${index}]: expected an object`);
      continue;
    }
    const tag = outbound.tag;
    if (typeof tag === "string" && tag.length > 0) {
      byTag.set(tag, outbound);
    }
    if (typeof outbound.type === "string" && PROXY_TYPES.has(outbound.type)) {
      proxyTags.add(tag);
    }
  }
  return { byTag, proxyTags };
}

function makeOutboundResolver({ byTag, proxyTags }) {
  return function resolveOutbound(value, where) {
    if (typeof value === "number") {
      if (!Number.isInteger(value)) {
        fail(`${where}: outbound id must be an integer, got ${value}`);
        return -1;
      }
      if (value > 0) {
        note(`${where}: positive id ${value} is a local Throne profile id; it must exist on the target machine`);
      }
      return value;
    }

    if (typeof value !== "string" || value.trim() === "") {
      fail(`${where}: expected an outbound tag or Throne id`);
      return -1;
    }

    const tag = value.trim();
    if (/^-?\d+$/.test(tag)) {
      return resolveOutbound(Number(tag), where);
    }

    const known = OUTBOUND_IDS.get(tag);
    if (known !== undefined) return known;

    const outbound = byTag.get(tag);
    if (outbound !== undefined) {
      if (outbound.type === "direct") return -2;
      if (outbound.type === "block") return -3;
      if (PROXY_TYPES.has(outbound.type)) {
        if (proxyTags.size === 1) {
          note(`${where}: "${tag}" is the only proxy outbound, mapped to -1 (the selected Throne profile)`);
          return -1;
        }
        fail(`${where}: "${tag}" is a proxy outbound, but the template has ${proxyTags.size} proxy outbounds; cannot choose one`);
        return -1;
      }
    }

    fail(`${where}: cannot map outbound "${value}" to a Throne id`);
    return -1;
  };
}

// Copy a rule tree, replacing every `outbound` value. Logical sub-rules are
// nested here too, so this cannot be a shallow map.
function mapOutbounds(node, where, resolveOutbound) {
  if (Array.isArray(node)) {
    return node.map((value, index) => mapOutbounds(value, `${where}[${index}]`, resolveOutbound));
  }
  if (!isObject(node)) return node;

  const result = {};
  for (const [key, value] of Object.entries(node)) {
    if (key === "outbound") {
      result[key] = resolveOutbound(value, `${where}.outbound`);
    } else {
      result[key] = mapOutbounds(value, `${where}.${key}`, resolveOutbound);
    }
  }
  return result;
}

function convertRuleSet(ruleSets, inputDir) {
  if (ruleSets === undefined) return undefined;
  if (!Array.isArray(ruleSets)) {
    fail("route.rule_set: expected an array");
    return undefined;
  }

  const tags = new Set();
  const result = ruleSets.map((ruleSet, index) => {
    const where = `route.rule_set[${index}]`;
    if (!isObject(ruleSet)) {
      fail(`${where}: expected an object`);
      return ruleSet;
    }
    if (typeof ruleSet.tag !== "string" || ruleSet.tag.trim() === "") {
      fail(`${where}: missing tag`);
      return ruleSet;
    }
    if (tags.has(ruleSet.tag)) {
      fail(`${where}: duplicate tag "${ruleSet.tag}"`);
    }
    tags.add(ruleSet.tag);

    const copy = structuredClone(ruleSet);
    if (copy.type === "local") {
      if (typeof copy.path === "string" && !isAbsolute(copy.path)) {
        copy.path = resolve(inputDir, copy.path);
        note(`${where}: local path resolved to ${copy.path}; it must exist on the target machine`);
      } else {
        note(`${where}: local rule-set path is machine-specific`);
      }
    } else if (copy.type === "remote") {
      // Throne rewrites raw.githubusercontent.com through its mirror setting.
    } else if (copy.type === "inline") {
      // Passed through to sing-box unchanged.
    } else {
      note(`${where}: unknown rule-set type "${copy.type}", copied as is`);
    }
    return copy;
  });

  return { result, tags };
}

function collectRuleSetReferences(rules) {
  const references = [];
  const walk = (node) => {
    if (Array.isArray(node)) {
      for (const value of node) walk(value);
      return;
    }
    if (!isObject(node)) return;
    for (const [key, value] of Object.entries(node)) {
      if (key === "rule_set" && Array.isArray(value)) {
        for (const tag of value) {
          if (typeof tag === "string") references.push(tag);
        }
      } else {
        walk(value);
      }
    }
  };
  walk(rules);
  return references;
}

function hasCondition(rules, keys) {
  let found = false;
  const walk = (node) => {
    if (found) return;
    if (Array.isArray(node)) {
      for (const value of node) walk(value);
      return;
    }
    if (!isObject(node)) return;
    for (const [key, value] of Object.entries(node)) {
      if (keys.has(key)) {
        found = true;
        return;
      }
      walk(value);
    }
  };
  walk(rules);
  return found;
}

function hasAction(rules, action) {
  let found = false;
  const walk = (node) => {
    if (found) return;
    if (Array.isArray(node)) {
      for (const value of node) walk(value);
      return;
    }
    if (!isObject(node)) return;
    if (node.action === action) {
      found = true;
      return;
    }
    for (const value of Object.values(node)) walk(value);
  };
  walk(rules);
  return found;
}

const config = readConfig(inputPath);
if (config !== undefined) {
  const route = config.route;
  if (!isObject(route)) {
    fail("route: expected an object");
  } else {
    const { byTag, proxyTags } = collectOutbounds(config);
    const resolveOutbound = makeOutboundResolver({ byTag, proxyTags });

    if (route.rules !== undefined && !Array.isArray(route.rules)) {
      fail("route.rules: expected an array");
    }
    const sourceRules = Array.isArray(route.rules) ? route.rules : [];
    const rules = sourceRules.map((rule, index) =>
      mapOutbounds(rule, `route.rules[${index}]`, resolveOutbound),
    );

    const convertedRuleSet = convertRuleSet(route.rule_set, dirname(inputPath));
    const ruleSetTags = convertedRuleSet?.tags ?? new Set();
    for (const tag of new Set(collectRuleSetReferences(rules))) {
      if (!ruleSetTags.has(tag)) {
        note(`rule_set "${tag}" is referenced but not defined in the template; Throne may provide it as a built-in`);
      }
    }

    const domainKeys = new Set([
      "domain",
      "domain_keyword",
      "domain_regex",
      "domain_suffix",
    ]);
    if (hasCondition(rules, domainKeys) && !hasAction(rules, "sniff")) {
      note("domain rules are present, but there is no action: sniff rule; domains may not be available in TUN mode");
    }

    if ("default_domain_resolver" in route) {
      note("route.default_domain_resolver is dropped: its DNS tag belongs to the standalone config; configure DNS in Throne instead");
    }
    for (const key of ["find_process", "auto_detect_interface"]) {
      if (key in route) note(`route.${key} is managed by Throne and was dropped`);
    }

    const output = {};
    output.rules = rules;
    if (convertedRuleSet !== undefined) output.rule_set = convertedRuleSet.result;
    output.final = resolveOutbound(route.final ?? "proxy", "route.final");
    for (const [key, value] of Object.entries(route)) {
      if (
        ["rules", "rule_set", "final", "default_domain_resolver", "find_process", "auto_detect_interface"].includes(
          key,
        )
      ) {
        continue;
      }
      output[key] = mapOutbounds(value, `route.${key}`, resolveOutbound);
    }

    for (const section of ["log", "dns", "inbounds", "outbounds", "experimental", "services", "endpoints"]) {
      if (config[section] !== undefined) {
        note(`top-level "${section}" is ignored: Throne supplies it`);
      }
    }

    if (errors.length === 0) {
      try {
        writeFileSync(outputPath, `${JSON.stringify(output, null, 2)}\n`);
        console.log(`wrote ${outputPath}`);
        console.log(
          `rules: ${output.rules.length}, rule_set: ${output.rule_set?.length ?? 0}, final: ${output.final}`,
        );
      } catch (error) {
        fail(`cannot write ${outputPath}: ${error.message}`);
      }
    }
  }
}

for (const message of notes) console.warn(`note: ${message}`);
if (errors.length > 0) {
  for (const message of errors) console.error(`error: ${message}`);
  process.exitCode = 1;
}
