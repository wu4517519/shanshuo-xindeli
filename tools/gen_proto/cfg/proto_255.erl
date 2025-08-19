%%----------------------------------------------------
%% 神装商店
%%
%% @author yzq
%%----------------------------------------------------
-module(proto_255).
-export([info/0, cfg/0]).
-include("protocol.hrl").

info() -> {
           "神装商店"
          ,["common.hrl"]
          }.

-spec cfg() -> [#rpc{}].
cfg() ->
    [
        #rpc{
            code = 25500
            ,req_desc = "神装商店信息"
            ,req = []
            ,reply = [
                {uint8, period, "周期数"}
                ,{uint32, day_time, "日过期时间"}
                ,{uint32, week_time, "周过期时间"}
                ,{uint32, month_time, "月过期时间"}
                ,{array, tuple, list, "道具信息", [
                    {uint32,    id,  "商品ID"}
                    ,{uint32,    price,  "价格"}
                    ,{uint32,    charge_id, "充值id"}
                    ,{uint8,    limit_type, "限购类型（1：天限购，2：周限购，3：月限购，4：永久限购）"}
                    ,{uint32,    buy_num,   "已买次数"}
                    ,{uint32,    limit_num,   "限购次数"}
                    ,{uint32,    original_price,   "原价"}
                    ,{uint32,    res_name,   "资源名"}
                    ,{uint32,    rank,   "排序"}
                    ,{uint32,    icon,   "icon"}
                    ,{array, tuple, award_list, "物品信息", [
                        {uint32,    item_id,  "物品ID"}
                        ,{uint32,    item_num,  "物品数量"}
                    ]}
                ]}
            ]
        }
   ].
