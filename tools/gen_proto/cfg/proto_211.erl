%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 七日登录
%%% @end
%%% Created :  9 Aug 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(proto_211).

-export([
		info/0
		,cfg/0
	]
).
-include("protocol.hrl").

info() -> {
		"七日登录协议"
		,[]
	}.

cfg() ->
    [
        #rpc{
            code = 21100
            , req_desc = "请求信息"
            , req = []
            , reply_desc = "返回信息数据"
            , reply = [
                {array, tuple, status_list, "状态列表",
                    [{uint8, day, "天数"}
                        , {uint8, status, "状态，1：不可领取，2：可领取，3：已领取"}
                    ]
                }
                , {uint8, type, "开启类型(0:旧版本，1：新版本)"}
            ]
        }
        , #rpc{
        code = 21101
        , req_desc = {"领取七日登录奖励[day:~w]", [day]}
        , req = [{uint8, day, "天数"}]
        , reply_desc = {"领取七日登录奖励[day:~w][code:~w][msg:~ts]", [day, code, msg]}
        , reply = [{uint8, code, "状态码，0：失败，1：成功"}
            , {string, msg, "附加消息"}
            , {uint8, day, "天数"}
        ]
    }
    ].
