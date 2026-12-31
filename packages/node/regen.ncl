# regen.sh as a build dep for recipes in other folders (node-lts): a Local's file is resolved
# against the .ncl that names it.
let { Local, .. } = import "minimal.ncl" in
{
  script = { file = "regen.sh" } | Local,
}
