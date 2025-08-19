%%%-------------------------------------------------------------------
%%% @author yzq <741287960@qq.com>
%%% @copyright (C) 2018, yzq
%%% @doc
%%% 许愿池头文件
%%% @end
%%% Created : 5 June 2018 by yzq
%%%-------------------------------------------------------------------
-define(wish_ver, 1).                     %% 版本号

-include("common.hrl").

-record(m_wish, {
            %% 版本
            ver = ?wish_ver             :: pos_integer()
            %% 许愿次数（用于领取奖励）
            , count = 0
            %% 本次是否暴击
            , is_double = ?false
           }
       ).
