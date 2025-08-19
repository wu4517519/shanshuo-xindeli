%%----------------------------------------------------
%% @doc 打印
%% 本文件在Xgame里面定义,更改需要更改xgame目录下的该文件
%% @author shawn 
%% @end
%%----------------------------------------------------
-ifndef(LIB_LOG_H_H_).
-define(LIB_LOG_H_H_, 1).

-define(LS(S), <<S/utf8>>).

%% 起码要R16B以上才可以 
-define(log_color_none   , "\e[m").
-define(log_color_red    , "\e[1m\e[31m").
-define(log_color_yellow , "\e[1m\e[33m").
-define(log_color_green  , "\e[0m\e[32m").
-define(log_color_black  , "\e[0;30m").
-define(log_color_blue   , "\e[0;34m").
-define(log_color_purple , "\e[0;35m").
-define(log_color_cyan   , "\e[0;36m").
-define(log_color_white  , "\e[0;37m").

-define(log_format_localtime, date:format_localtime()).

%% 自定格式信息输出，相当于io:format，支持中文输出
-define(P(F, A), io:format("~ts", [io_lib:format(F, A)])).
-define(P(F), ?P(F, [])).

-ifdef(debug).
%% -define(DEBUG(Msg),               io:format(lists:concat(["##[DEBUG][~ts][~w:~w]", Msg, "~n"]), [?log_format_localtime, ?MODULE, ?LINE])).
%% -define(DEBUG(F, A),              io:format(lists:concat(["##[DEBUG][~ts][~w:~w]",  F, "~n"]), [?log_format_localtime, ?MODULE, ?LINE | A])).
%% -define(DEBUG_COLOR(Color, Msg),  io:format(lists:concat([Color, "##[DEBUG][~ts][~w:~w]", ?log_color_none, Msg, "~n"]), [?log_format_localtime, ?MODULE, ?LINE])).
%% -define(DEBUG_COLOR(Color, F, A), io:format(lists:concat([Color, "##[DEBUG][~ts][~w:~w]", ?log_color_none, F, "~n"]), [?log_format_localtime, ?MODULE, ?LINE | A])).
%% -define(INFO(Msg),                io:format(lists:concat([?log_color_green, "##[INFO][~ts][~w:~w]", ?log_color_none, Msg, "~n"]), [?log_format_localtime, ?MODULE, ?LINE])).
%% -define(INFO(F, A),               io:format(lists:concat([?log_color_green, "##[INFO][~ts][~w:~w]", ?log_color_none, F, "~n"]), [?log_format_localtime, ?MODULE, ?LINE | A])).
%% -define(WARN(Msg),                io:format(lists:concat([?log_color_yellow, "##[WARN][~ts][~w:~w]", ?log_color_none, Msg, "~n"]), [?log_format_localtime, ?MODULE, ?LINE])).
%% -define(WARN(F, A),               io:format(lists:concat([?log_color_yellow, "##[WARN][~ts][~w:~w]", ?log_color_none, F, "~n"]), [?log_format_localtime, ?MODULE, ?LINE | A])).
%% -define(ERR(Msg),                 io:format(lists:concat([?log_color_red, "##[ERROR][~ts][~w:~w]", ?log_color_none, Msg, "~n"]), [?log_format_localtime, ?MODULE, ?LINE])).
%% -define(ERR(F, A),                io:format(lists:concat([?log_color_red, "##[ERROR][~ts][~w:~w]", ?log_color_none, F, "~n"]), [?log_format_localtime, ?MODULE, ?LINE | A])).
-define(DEBUG(Msg), lager:debug(Msg)).
-define(DEBUG(F, Msg), lager:debug(io_lib:format(F, Msg))).
-else.
-define(DEBUG(Msg), ok).
-define(DEBUG(F, A), ok).
%% -define(INFO(Msg), logger:info(Msg, [], ?MODULE, ?LINE)).
%% -define(INFO(F, A), logger:info(F, A, ?MODULE, ?LINE)).
%% -define(ERR(Msg), logger:error(Msg, [], ?MODULE, ?LINE)).
%% -define(ERR(F, A), logger:error(F, A, ?MODULE, ?LINE)).
%% -define(ELOG(F, A), logger:err_log(F, A, ?MODULE, ?LINE)).
%% -define(WARNING(Msg), logger:warning(Msg, [], ?MODULE, ?LINE)).
%% -define(WARNING(F, A), logger:warning(F, A, ?MODULE, ?LINE)).
-endif.
-define(WARN(Msg), lager:warning(Msg)).
-define(WARN(F, Msg), lager:warning(io_lib:format(F, Msg)).
-define(INFO(Msg), lager:info(Msg)).
-define(INFO(F, Msg), lager:info(io_lib:format(F, Msg))).
-define(ERR(Msg), lager:error(Msg)).
-define(ERR(F, Msg), lager:error(io_lib:format(F, Msg))).

-ifdef(combat_debug).
-define(COMBAT_INFO(Msg), lager:debug(Msg)).
-define(COMBAT_INFO(F, Msg), lager:debug(io_lib:format(F, Msg))).
%% -define(COMBAT_INFO(Msg), logger:debug(Msg, [], ?MODULE, ?LINE)).
%% -define(COMBAT_INFO(F, A), logger:debug(F, A, ?MODULE, ?LINE)).
-else.
-define(COMBAT_INFO(Msg), ok).
-define(COMBAT_INFO(F, A), ok).
-endif.

-ifdef(data_debug).
-define(SEND_ERR(ConnPid, F, A), logger:send_error(ConnPid, F, A, ?MODULE, ?LINE)).
-define(DATA_ERR(F, A), logger:data_error(F, A, ?MODULE, ?LINE)).
-else.
-define(SEND_ERR(_ConnPid, F, A), ?ERR(F, A)).
-define(DATA_ERR(F, A), ?ERR(F, A)).
-endif.

-define(ERR_SEND_TYPE_FATAL, 1).   
-define(ERR_SEND_TYPE_ERR, 2).   
-define(ERR_SEND_TYPE_WARN, 3).   
-define(ERR_SEND_TYPE_INFO, 4).   
-define(ERR_SEND_TYPE_DEBUG, 5).   

-define(ERR_SEND(ErrLev, Title, Msg, Stack), server_monitor:error_log({ErrLev, Title, Msg, ?MODULE, ?LINE, Stack})).
-define(ERR_SEND(ErrLev, Title, Msg), ?ERR_SEND(ErrLev, Title, Msg, util:get_stacktrace())).
-define(ERR_SEND(Title, Msg), ?ERR_SEND(?ERR_SEND_TYPE_ERR, Title, Msg, util:get_stacktrace())).

-endif.
