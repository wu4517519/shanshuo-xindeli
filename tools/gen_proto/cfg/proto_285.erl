%%----------------------------------------------------
%% 情人节大作战活动
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(proto_285).
-export([info/0, cfg/0]).
-include("protocol.hrl").

info() -> {
    "情人节活动"
    ,["common.hrl"]
}.

-spec cfg() -> [#rpc{}].
cfg() ->
    [
        #rpc{
            code = 28500
            ,req_desc = "情人节大作战信息"
            ,req = []
            ,reply_desc = "情人节大作战信息"
            ,reply = [
                {uint32, end_time, "剩余时间"}
                ,{uint32, lev, "当前奖励等级"}
                ,{uint32, score, "当前等级全服积分"}
                ,{uint32, max_score, "当前等级全服最大积分"}
                ,{uint32, my_score, "我的积分"}
                ,{uint32, acc_score, "当前累计积分"}
                ,{uint32, max_acc_score, "最大累计积分"}
                ,{array, single, reward, "已领取过的奖励id", [
                    {uint32, id, "奖励id"}
                ]}
            ]
        }
        ,#rpc{
            code = 28501
            ,req_desc = "领取奖励"
            ,req = [
                {array, single, reward_list, "奖励序号列表", [
                    {uint32, id, "奖励序号"}
                ]}
            ]
            ,reply_desc = "领取奖励"
            ,reply = [
                {uint8, flag, "是否成功 是：1 否：0"}
                ,{string, msg, "信息"}
            ]
        }
        ,#rpc{
            code = 28502
            ,req_desc = "捐献物品"
            ,req = [
                {uint32, id, "id"}
                ,{uint32, num, "个数"}
            ]
            ,reply_desc = "捐献物品"
            ,reply = [
                {uint8,  code,  "结果状态(0:失败 1:成功)"}
                ,{string,  msg, "结果信息"}
                ,{uint32, id, "id"}
            ]
        }
        
].