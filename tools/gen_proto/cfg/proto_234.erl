%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 战力礼包协议
%%% @end
%%% Created : 30 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(proto_234).

-export([
		info/0
		,cfg/0
	]
).
-include("protocol.hrl").

info() -> {
		"战力礼包协议"
		,["common.hrl", "power_gift.hrl"]
	}.

cfg() ->
	[
     #rpc{
          code = 23400
          , req_desc = "请求战力礼包信息"
          , req = []
          , reply_desc = "返回战力礼包信息"
          , reply =
              [{array, power_gift, gifts, "以领取奖励信息", ?p_g_set(power_gift_list,
                 [{uint8, id, "战力礼包Id"}
                  , {uint8, status, "状态"}
                 ])
               }
              ]
         }
     , #rpc{
            code = 23402
            , req_desc = "战力礼包标签页状态"
            , req = []
            , reply_desc = "战力礼包标签页状态"
            , reply =
                [{uint8, code, "状态码, 0：不显示标签，1：显示标签，2：红点"}]
           }
     , #rpc{
            code = 23403
            , req_desc = "领取战力礼包"
            , req = [{uint8, id, "战力礼包Id"}]
            , reply_desc = "领取战力礼包"
            , reply =
                [{uint8, code, "状态码, 0:失败，1：成功"}
                 , {string, msg, "附加信息"}
                 , {uint8, id, "战力礼包Id"}
                ]
           }
	].
