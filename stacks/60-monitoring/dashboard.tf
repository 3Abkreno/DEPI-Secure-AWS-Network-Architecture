# One CloudWatch dashboard for the whole project.
# Every chart finds its resources by itself (SEARCH), so it keeps working
# when a server is replaced, and it needs nothing from the other stacks.
locals {
  dash_region = "us-east-1"
  # One entry per chart: title, where to look, which metric, how to add it up
  dash_charts = [
    {
      title = "CloudFront: requests"
      dims  = "AWS/CloudFront,DistributionId,Region"
      name  = "Requests"
      stat  = "Sum"
    },
    {
      title = "ALB: requests"
      dims  = "AWS/ApplicationELB,LoadBalancer"
      name  = "RequestCount"
      stat  = "Sum"
    },
    {
      title = "ALB: response time (seconds)"
      dims  = "AWS/ApplicationELB,LoadBalancer"
      name  = "TargetResponseTime"
      stat  = "Average"
    },
    {
      title = "ALB: healthy servers per group"
      dims  = "AWS/ApplicationELB,TargetGroup,LoadBalancer"
      name  = "HealthyHostCount"
      stat  = "Average"
    },
    {
      title = "Scale-out tier: CPU %"
      dims  = "AWS/EC2,AutoScalingGroupName"
      name  = "CPUUtilization"
      stat  = "Average"
    },
    {
      title = "All servers: CPU %"
      dims  = "AWS/EC2,InstanceId"
      name  = "CPUUtilization"
      stat  = "Average"
    },
    {
      title = "Transit Gateway: bytes in per attachment"
      dims  = "AWS/TransitGateway,TransitGateway,TransitGatewayAttachment"
      name  = "BytesIn"
      stat  = "Sum"
    },
    {
      title = "All servers: network out (bytes)"
      dims  = "AWS/EC2,InstanceId"
      name  = "NetworkOut"
      stat  = "Sum"
    },
  ]
  dash_header = [{
    type   = "text"
    x      = 0
    y      = 0
    width  = 24
    height = 2
    properties = {
      markdown = "# Secure AWS Network\nEdge, app, scale-out, transit and flow logs"
    }
  }]
  dash_waf = [{
    type   = "metric"
    x      = 0
    y      = 2
    width  = 24
    height = 6
    properties = {
      title   = "WAF: allowed and blocked requests"
      region  = local.dash_region
      view    = "timeSeries"
      stacked = false
      stat    = "Sum"
      period  = 60
      metrics = [
        ["AWS/WAFV2", "AllowedRequests", "WebACL", "secure-net-waf", "Rule", "ALL"],
        ["AWS/WAFV2", "BlockedRequests", "WebACL", "secure-net-waf", "Rule", "ALL"],
      ]
    }
  }]
  # Two charts per row, starting under the WAF chart
  dash_search = [
    for i, c in local.dash_charts : {
      type   = "metric"
      x      = (i % 2) * 12
      y      = 8 + floor(i / 2) * 6
      width  = 12
      height = 6
      properties = {
        title   = c.title
        region  = local.dash_region
        view    = "timeSeries"
        stacked = false
        period  = 60
        metrics = [[{
          expression = "SEARCH('{${c.dims}} MetricName=\"${c.name}\"', '${c.stat}', 60)"
          id         = "e${i}"
          label      = ""
        }]]
      }
    }
  ]
  flow_source = "SOURCE '${aws_cloudwatch_log_group.flow.name}'"
  flow_rejected = join(" | ", [
    local.flow_source,
    "filter action = 'REJECT'",
    "stats count(*) as attempts by srcAddr, dstPort",
    "sort attempts desc",
    "limit 10",
  ])
  dash_logs = [
    {
      type   = "log"
      x      = 0
      y      = 32
      width  = 12
      height = 6
      properties = {
        title  = "Flow Logs: accepted and rejected"
        region = local.dash_region
        view   = "table"
        query  = "${local.flow_source} | stats count(*) as flows by action"
      }
    },
    {
      type   = "log"
      x      = 12
      y      = 32
      width  = 12
      height = 6
      properties = {
        title  = "Flow Logs: top rejected sources"
        region = local.dash_region
        view   = "table"
        query  = local.flow_rejected
      }
    },
  ]
}
resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "secure-net"
  dashboard_body = jsonencode({
    widgets = concat(local.dash_header, local.dash_waf, local.dash_search, local.dash_logs)
  })
}
output "dashboard_url" {
  value = "https://console.aws.amazon.com/cloudwatch/home?region=us-east-1#dashboards:name=secure-net"
}
