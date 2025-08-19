%%----------------------------------------------------
%% 个推触发礼包
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(proto_280).
-export([info/0, cfg/0]).
-include("protocol.hrl").

info() -> {
    "个推触发礼包"
    ,["common.hrl", "quest.hrl"]
}.

-spec cfg() -> [#rpc{}].
cfg() ->
    [
        #rpc{
            code = 28000
            ,req_desc = "个推触发礼包基础信息"
            ,req = [
            ]
            ,reply_desc = "个推触发礼包基础信息"
            ,reply = [
                {array, tuple, gifts, "礼包信息",[
                    {uint32, end_time, "结束时间"}
                    ,{uint8, count, "已购买次数"}
                    ,{uint32, award_id, "礼包id"}
                ]}
            ]
        }
        
].