%%----------------------------------------------------
%% 元旦充值返利
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(proto_281).
-export([info/0, cfg/0]).
-include("protocol.hrl").

info() -> {
    "元旦充值返利"
    ,["common.hrl", "quest.hrl"]
}.

-spec cfg() -> [#rpc{}].
cfg() ->
    [
        #rpc{
            code = 28100
            ,req_desc = "元旦充值返利基础信息"
            ,req = [
            ]
            ,reply_desc = "元旦充值返利基础信息"
            ,reply = [
                {uint32, start_time, "开始时间"}
                ,{uint32, end_time, "结束时间"}
                ,{uint32, rsidue_gold, "剩余钻石"}
            ]
        }
        ,#rpc{
            code = 28101
            ,req_desc = "点击充值"
            ,req = [
            ]
            ,reply_desc = "点击充值"
            ,reply = [
                {uint8, code, "结果，1：成功，0：失败"}
                ,{string, msg, "附加信息"}
            ]
        }
        ,#rpc{
            code = 28102
            ,req_desc = "活动红点"
            ,req = [
            ]
            ,reply_desc = "活动红点"
            ,reply = [
                {uint8, code, "结果，1：有，0：无"}
                ,{string, msg, "附加信息"}
            ]
        }
        ,#rpc{
            code = 28103
            ,req_desc = "点击活动图标"
            ,req = [
            ]
            ,reply_desc = "点击活动图标"
            ,reply = [
                {uint8, code, "结果，1：成功，0：失败"}
                ,{string, msg, "附加信息"}
            ]
        }
        
].